MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-sched-taprio-txtime-v3-1-ab3d6f3adc4d@certik.com>
X-B4-Tracking: v=1; b=H4sIAKJyJWsC/yWMywrCMBBFf6XM2oGmLWL9FXGRx2hGNCmZUQql/
 26iy3u452wgVJgEzt0GhT4snFMd46EDH226E3KoG4Z+OJrBnFB8pIBql8IZdVV+EbreuNFN5Od
 5gmouhW68/qoXSKRw/UN5uwd5bb12c1aqW2zysSGhFDTnJzYO+/4FJMMHEZwAAAA=
X-Change-ID: 20261218-sched-taprio-txtime-b01b3b4ec994
From: Dickson Wu <dickson.wu@certik.com>
Date: Fri, 18 Dec 2026 17:56:28 +0000
Subject: [PATCH net v3] net/sched: taprio: check the usable txtime window
To: netdev@vger.kernel.org
Cc: vinicius.gomes@intel.com, jhs@mojatatu.com, jiri@resnulli.us, 
 davem@davemloft.net, edumazet@kernel.org, kuba@kernel.org, 
 pabeni@redhat.com, willemb@google.com, horms@kernel.org, 
 vedang.patel@intel.com
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797616290; l=12588;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=KR1L0Yq2/g5721LhjkG60NlGOF4etapSOoFrVE0fa/8=;
 b=m9Sj34Rv9p4ade2L2zrgvxQ/cNR/d3lH54KSkfIdaubBtqWLAt5A4DAMJUBDhNsoomGOnsv5U
 Kgfy53WKbeIBzauokm7hgtI1yx6wR2V7t46BXd8gqJYhpJef9MlQU4h
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In txtime-assist mode, find_entry_to_transmit() compares a packet's
transmission time with the configured entry interval. A cycle can end
an entry earlier, leaving a window shorter than the packet. The
function still selects that entry, and get_packet_txtime() retries
one cycle at a time while holding the qdisc lock. It never finds a
window that fits.

The search also considers an entry starting exactly at the cycle end,
even though the schedule restarts at its first entry there. Stop the
search at the cycle boundary and compare against the usable window.
A packet that fits no usable entry in either schedule takes the
existing drop path.

A link speed change can make the search and retry loop disagree if
they compute the packet duration separately. Pass one duration from
the caller so both checks use the same value.

During an oper-to-admin transition, a packet may fit no usable window
in the current oper cycle but fit a later cycle extended up to the
admin base. Check the earliest such cycle with one bounded search,
including an entry starting at that cycle. If it still cannot fit,
search admin from its base. A retry may also move minimum_time past
the admin base after using an extended oper window. Switch to admin
before the next search in that case.

An entry may have a next_txtime in a later oper cycle. Compute the
projected interval end in that cycle, accounting for its extension,
instead of shifting the current cycle's end. Otherwise a packet that
fits the extended window can be dropped.

A projected entry can also hide an earlier fitting window in the
extended oper cycle. Probe that cycle even when the normal search
finds an entry. Use an earlier fitting extended window while leaving
a normal candidate on its ordinary retry path.

Normalize the cycle remainder and start an admin search no earlier
than its base time. Reject SO_TXTIME timestamps before the oper base
so validation does not use a cycle before that schedule starts.
Validate SO_TXTIME against a pending admin schedule when the timestamp
reaches its base.

Let a packet start exactly when its gate opens and end exactly when it
closes, for SO_TXTIME timestamps as well as generated txtimes. The old
checks rejected both. A start time at the entry end stays invalid even
when the packet's duration rounds to zero.

An unprivileged user can trigger the lockup in a user and network
namespace with one packet.

A reproducer is available on request.

This bug was found and the fix prepared with AI coding tools (OpenAI Codex
agents, with review by Claude).

Fixes: 4cfd5779bd6e ("taprio: Add support for txtime-assist mode")
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
Changes in v3:
- Reject SO_TXTIME timestamps before the oper base.
- Accept a start exactly at gate open and an end exactly at gate close;
  keep a start at gate close invalid even for a zero duration.
- Validate SO_TXTIME against admin when the timestamp reaches its base.
- Search the earliest future extended oper cycle once, including an entry
  at its start.
- Recompute projected interval ends in their own cycles, including the
  extension.
- Compare projected candidates with the extended oper cycle, keeping
  the ordinary retry when the extended result is later.
- Move to admin before retrying after its base.
- v2: https://lore.kernel.org/r/20261210-sched-taprio-v2c-v2-1-7042eb1abe72@certik.com
- v1: https://lore.kernel.org/r/20261205-sched-taprio2-v1-1-09c11317bcad@certik.com

 net/sched/sch_taprio.c | 109 +++++++++++++++++++++++++++++++++++++++----------
 1 file changed, 88 insertions(+), 21 deletions(-)

diff --git a/net/sched/sch_taprio.c b/net/sched/sch_taprio.c
index 4f69ef3d847a..fbfccad0eb11 100644
--- a/net/sched/sch_taprio.c
+++ b/net/sched/sch_taprio.c
@@ -228,13 +228,15 @@ static void switch_schedules(struct taprio_sched *q,
 }
 
 /* Get how much time has been already elapsed in the current cycle. */
-static s32 get_cycle_time_elapsed(struct sched_gate_list *sched, ktime_t time)
+static s64 get_cycle_time_elapsed(struct sched_gate_list *sched, ktime_t time)
 {
 	ktime_t time_since_sched_start;
-	s32 time_elapsed;
+	s64 time_elapsed;
 
 	time_since_sched_start = ktime_sub(time, sched->base_time);
-	div_s64_rem(time_since_sched_start, sched->cycle_time, &time_elapsed);
+	div64_s64_rem(time_since_sched_start, sched->cycle_time, &time_elapsed);
+	if (time_elapsed < 0)
+		time_elapsed += sched->cycle_time;
 
 	return time_elapsed;
 }
@@ -244,7 +246,7 @@ static ktime_t get_interval_end_time(struct sched_gate_list *sched,
 				     struct sched_entry *entry,
 				     ktime_t intv_start)
 {
-	s32 cycle_elapsed = get_cycle_time_elapsed(sched, intv_start);
+	s64 cycle_elapsed = get_cycle_time_elapsed(sched, intv_start);
 	ktime_t intv_end, cycle_ext_end, cycle_end;
 
 	cycle_end = ktime_add_ns(intv_start, sched->cycle_time - cycle_elapsed);
@@ -334,19 +336,18 @@ static struct sched_entry *find_entry_to_transmit(struct sk_buff *skb,
 						  ktime_t time,
 						  ktime_t *interval_start,
 						  ktime_t *interval_end,
+						  ktime_t packet_transmit_time,
 						  bool validate_interval)
 {
-	ktime_t curr_intv_start, curr_intv_end, cycle_end, packet_transmit_time;
+	ktime_t curr_intv_start, curr_intv_end, cycle_end;
 	ktime_t earliest_txtime = KTIME_MAX, txtime, cycle, transmit_end_time;
 	struct sched_entry *entry = NULL, *entry_found = NULL;
-	struct taprio_sched *q = qdisc_priv(sch);
 	struct net_device *dev = qdisc_dev(sch);
 	bool entry_available = false;
-	s32 cycle_elapsed;
+	s64 cycle_elapsed;
 	int tc, n;
 
 	tc = netdev_get_prio_tc_map(dev, skb->priority);
-	packet_transmit_time = length_to_duration(q, qdisc_pkt_len(skb));
 
 	*interval_start = 0;
 	*interval_end = 0;
@@ -364,19 +365,20 @@ static struct sched_entry *find_entry_to_transmit(struct sk_buff *skb,
 		curr_intv_end = get_interval_end_time(sched, admin, entry,
 						      curr_intv_start);
 
-		if (ktime_after(curr_intv_start, cycle_end))
+		if (!ktime_before(curr_intv_start, cycle_end))
 			break;
 
 		if (!(entry->gate_mask & BIT(tc)) ||
-		    packet_transmit_time > entry->interval)
+		    packet_transmit_time > ktime_sub(curr_intv_end, curr_intv_start))
 			continue;
 
 		txtime = entry->next_txtime;
 
 		if (ktime_before(txtime, time) || validate_interval) {
 			transmit_end_time = ktime_add_ns(time, packet_transmit_time);
-			if ((ktime_before(curr_intv_start, time) &&
-			     ktime_before(transmit_end_time, curr_intv_end)) ||
+			if ((!ktime_after(curr_intv_start, time) &&
+			     ktime_before(time, curr_intv_end) &&
+			     !ktime_after(transmit_end_time, curr_intv_end)) ||
 			    (ktime_after(curr_intv_start, time) && !validate_interval)) {
 				entry_found = entry;
 				*interval_start = curr_intv_start;
@@ -389,7 +391,8 @@ static struct sched_entry *find_entry_to_transmit(struct sk_buff *skb,
 				entry_available = true;
 				entry_found = entry;
 				*interval_start = ktime_add_ns(curr_intv_start, cycle);
-				*interval_end = ktime_add_ns(curr_intv_end, cycle);
+				*interval_end = get_interval_end_time(sched, admin, entry,
+								      *interval_start);
 			}
 		} else if (ktime_before(txtime, earliest_txtime) &&
 			   !entry_available) {
@@ -397,7 +400,7 @@ static struct sched_entry *find_entry_to_transmit(struct sk_buff *skb,
 			entry_found = entry;
 			n = div_s64(ktime_sub(txtime, curr_intv_start), cycle);
 			*interval_start = ktime_add(curr_intv_start, n * cycle);
-			*interval_end = ktime_add(curr_intv_end, n * cycle);
+			*interval_end = get_interval_end_time(sched, admin, entry, *interval_start);
 		}
 	}
 
@@ -410,13 +413,23 @@ static bool is_valid_interval(struct sk_buff *skb, struct Qdisc *sch)
 	struct sched_gate_list *sched, *admin;
 	ktime_t interval_start, interval_end;
 	struct sched_entry *entry;
+	int packet_transmit_time;
+
+	packet_transmit_time = length_to_duration(q, qdisc_pkt_len(skb));
 
 	rcu_read_lock();
 	sched = rcu_dereference(q->oper_sched);
 	admin = rcu_dereference(q->admin_sched);
+	if (admin && admin != sched &&
+	    !ktime_before(skb->tstamp, admin->base_time))
+		sched = admin;
 
-	entry = find_entry_to_transmit(skb, sch, sched, admin, skb->tstamp,
-				       &interval_start, &interval_end, true);
+	if (!sched || ktime_before(skb->tstamp, sched->base_time))
+		entry = NULL;
+	else
+		entry = find_entry_to_transmit(skb, sch, sched, admin, skb->tstamp,
+					       &interval_start, &interval_end,
+					       packet_transmit_time, true);
 	rcu_read_unlock();
 
 	return entry;
@@ -491,7 +504,7 @@ static long get_packet_txtime(struct sk_buff *skb, struct Qdisc *sch)
 	rcu_read_lock();
 	admin = rcu_dereference(q->admin_sched);
 	sched = rcu_dereference(q->oper_sched);
-	if (admin && ktime_after(minimum_time, admin->base_time))
+	if (admin && !ktime_before(minimum_time, admin->base_time))
 		switch_schedules(q, &admin, &sched);
 
 	/* Until the schedule starts, all the queues are open */
@@ -504,12 +517,63 @@ static long get_packet_txtime(struct sk_buff *skb, struct Qdisc *sch)
 	packet_transmit_time = length_to_duration(q, len);
 
 	do {
+		struct sched_entry *extended_entry;
+		ktime_t extended_start, extended_end, extended_txtime;
+		ktime_t extended_cycle, next_cycle, candidate_txtime;
+
 		sched_changed = false;
+		if (admin && admin != sched &&
+		    !ktime_before(minimum_time, admin->base_time))
+			sched = admin;
 
 		entry = find_entry_to_transmit(skb, sch, sched, admin,
 					       minimum_time,
 					       &interval_start, &interval_end,
-					       false);
+					       packet_transmit_time, false);
+		if (admin && admin != sched && sched->cycle_time_extension > 0) {
+			extended_cycle = admin->base_time - sched->cycle_time_extension;
+			extended_cycle -= get_cycle_time_elapsed(sched, extended_cycle);
+			next_cycle = minimum_time;
+			next_cycle -= get_cycle_time_elapsed(sched, minimum_time);
+			next_cycle += sched->cycle_time;
+			extended_cycle = max_t(ktime_t, extended_cycle, next_cycle);
+			if (ktime_before(extended_cycle, admin->base_time)) {
+				extended_entry = find_entry_to_transmit(skb, sch, sched,
+									admin, extended_cycle,
+									&extended_start,
+									&extended_end,
+									packet_transmit_time,
+									false);
+				if (extended_entry) {
+					extended_txtime = max3(extended_entry->next_txtime,
+							       extended_cycle, extended_start);
+					candidate_txtime = KTIME_MAX;
+					if (entry) {
+						candidate_txtime = max3(entry->next_txtime,
+									minimum_time,
+									interval_start);
+					}
+					if (ktime_before(extended_txtime, admin->base_time) &&
+					    ktime_before(extended_txtime, extended_end) &&
+					    !ktime_after(ktime_add(extended_txtime,
+								   packet_transmit_time),
+							  extended_end) &&
+					    (!entry || ktime_before(extended_txtime,
+								      candidate_txtime))) {
+						entry = extended_entry;
+						interval_start = extended_start;
+						interval_end = extended_end;
+						minimum_time = extended_cycle;
+					}
+				}
+			}
+		}
+		if (!entry && admin && admin != sched) {
+			sched = admin;
+			minimum_time = max_t(ktime_t, minimum_time, admin->base_time);
+			sched_changed = true;
+			continue;
+		}
 		if (!entry) {
 			txtime = 0;
 			goto done;
@@ -520,8 +584,9 @@ static long get_packet_txtime(struct sk_buff *skb, struct Qdisc *sch)
 		txtime = max_t(ktime_t, txtime, interval_start);
 
 		if (admin && admin != sched &&
-		    ktime_after(txtime, admin->base_time)) {
+		    !ktime_before(txtime, admin->base_time)) {
 			sched = admin;
+			minimum_time = max_t(ktime_t, minimum_time, admin->base_time);
 			sched_changed = true;
 			continue;
 		}
@@ -532,9 +597,11 @@ static long get_packet_txtime(struct sk_buff *skb, struct Qdisc *sch)
 		/* Update the txtime of current entry to the next time it's
 		 * interval starts.
 		 */
-		if (ktime_after(transmit_end_time, interval_end))
+		if (!ktime_before(txtime, interval_end) ||
+		    ktime_after(transmit_end_time, interval_end))
 			entry->next_txtime = ktime_add(interval_start, sched->cycle_time);
-	} while (sched_changed || ktime_after(transmit_end_time, interval_end));
+	} while (sched_changed || !ktime_before(txtime, interval_end) ||
+		 ktime_after(transmit_end_time, interval_end));
 
 	entry->next_txtime = transmit_end_time;
 
-- 
2.43.0
