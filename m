MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-sched-taprio-v2c-v2-1-7042eb1abe72@certik.com>
X-B4-Tracking: v=1; b=H4sIAN0QGmsC/yWMSwrDMAwFrxK0rsARaRa9SunCH6VWKXaw3BAIu
 XvtdjnDe3OAchFWuA0HFN5EJacGdBnAR5uejBIaAxmaRxoNqo8csNq1SMaNPF7DFGierDOLg3Z
 bCy+y/5J3SFzh8Zf6cS/2tcf6zFlldMUmH7tSTqHm/Mbu4Ty/C17h6ZkAAAA=
X-Change-ID: 20261210-sched-taprio-v2c-5d4d264ab0fb
From: Dickson Wu <dickson.wu@certik.com>
Date: Wed, 09 Dec 2026 14:04:44 +0000
Subject: [PATCH net v2] net/sched: taprio: check the usable txtime window
To: netdev@vger.kernel.org
Cc: vinicius.gomes@intel.com, jhs@mojatatu.com, jiri@resnulli.us, 
 davem@davemloft.net, edumazet@kernel.org, kuba@kernel.org, 
 pabeni@redhat.com, willemb@google.com, horms@kernel.org, 
 vedang.patel@intel.com
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796870365; l=7657;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=EUcTRpjuK/5ciD/ZUvnk92GMJsXRoouUY4Bpua2zDQg=;
 b=AoVzxcXyIQ1YQyW82KlRzKF4s6e8Wh/Q7NkujJBCFWFZA0R/Whu+RAGIR1W4lDT0QYoowPUlY
 LVUM3Rxu7NJBoHKzHmJO60xB4NDhWvlOuFxLmL/XnZ7oirSFKle6JVn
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
A packet that fits no active entry takes the existing drop path.

A link speed change can make the search and retry loop disagree if
they compute the packet duration separately. Pass one duration from
the caller so both checks use the same value.

When a future admin schedule replaces an oper schedule, the search
can use a time before the admin base. A negative signed remainder then
puts the apparent cycle end one cycle late, allowing a packet into an
entry whose real window is too short. Normalize the remainder and
start searching the admin schedule no earlier than its base time.

An unprivileged user can trigger the lockup in a user and network
namespace with one packet. A peer can trigger it by eliciting a large
reply when the host has such a schedule configured.

A reproducer is available on request.

Fixes: 4cfd5779bd6e ("taprio: Add support for txtime-assist mode")
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
Changes in v2:
- Pass one packet duration into the search, addressing Sashiko's
  speed-change finding.
- Normalize the cycle remainder and clamp an oper-to-admin search to
  the admin base, addressing Sashiko's future-base finding.
- Remove the stale search comment. Raw gate-duration accounting is a
  separate reporting and max-SDU issue; enqueue checks the clipped
  window.
- v1: https://lore.kernel.org/r/20261205-sched-taprio2-v1-1-09c11317bcad@certik.com

Tested on net 39938b43216:
- In the future-admin-base case, base sent one 6,250-byte UDP packet
  with no qdisc drop; v2 dropped it.
- The original 1,400-byte reproducer timed out on base; v2 sent the
  packet and exited normally.
- A 45-second speed stress completed with 51,746 changes on base and
  51,103 on v2; neither run hit the race.
- taprio.json: 12 pass, 0 fail, 2 dependency skips on both sides.
- W=1 sch_taprio.o built on x86_64 and i386 with zero warnings on
  both sides. The v2 bzImage booted in KVM. Strict checkpatch reported
  0 errors, 0 warnings and 0 checks.

This was found and the fix prepared with AI coding tools (OpenAI Codex
agents, with review by Claude). I went over the analysis, the review
and the patch before signing off.

 net/sched/sch_taprio.c | 35 +++++++++++++++++------------------
 1 file changed, 17 insertions(+), 18 deletions(-)

diff --git a/net/sched/sch_taprio.c b/net/sched/sch_taprio.c
index 4f69ef3d8..50edeaa3c 100644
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
@@ -323,10 +325,6 @@ static void taprio_update_queue_max_sdu(struct taprio_sched *q,
 	}
 }
 
-/* Returns the entry corresponding to next available interval. If
- * validate_interval is set, it only validates whether the timestamp occurs
- * when the gate corresponding to the skb's traffic class is open.
- */
 static struct sched_entry *find_entry_to_transmit(struct sk_buff *skb,
 						  struct Qdisc *sch,
 						  struct sched_gate_list *sched,
@@ -334,19 +332,18 @@ static struct sched_entry *find_entry_to_transmit(struct sk_buff *skb,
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
@@ -364,11 +361,11 @@ static struct sched_entry *find_entry_to_transmit(struct sk_buff *skb,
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
@@ -416,7 +413,8 @@ static bool is_valid_interval(struct sk_buff *skb, struct Qdisc *sch)
 	admin = rcu_dereference(q->admin_sched);
 
 	entry = find_entry_to_transmit(skb, sch, sched, admin, skb->tstamp,
-				       &interval_start, &interval_end, true);
+				       &interval_start, &interval_end,
+				       length_to_duration(q, qdisc_pkt_len(skb)), true);
 	rcu_read_unlock();
 
 	return entry;
@@ -491,7 +489,7 @@ static long get_packet_txtime(struct sk_buff *skb, struct Qdisc *sch)
 	rcu_read_lock();
 	admin = rcu_dereference(q->admin_sched);
 	sched = rcu_dereference(q->oper_sched);
-	if (admin && ktime_after(minimum_time, admin->base_time))
+	if (admin && !ktime_before(minimum_time, admin->base_time))
 		switch_schedules(q, &admin, &sched);
 
 	/* Until the schedule starts, all the queues are open */
@@ -509,7 +507,7 @@ static long get_packet_txtime(struct sk_buff *skb, struct Qdisc *sch)
 		entry = find_entry_to_transmit(skb, sch, sched, admin,
 					       minimum_time,
 					       &interval_start, &interval_end,
-					       false);
+					       packet_transmit_time, false);
 		if (!entry) {
 			txtime = 0;
 			goto done;
@@ -520,8 +518,9 @@ static long get_packet_txtime(struct sk_buff *skb, struct Qdisc *sch)
 		txtime = max_t(ktime_t, txtime, interval_start);
 
 		if (admin && admin != sched &&
-		    ktime_after(txtime, admin->base_time)) {
+		    !ktime_before(txtime, admin->base_time)) {
 			sched = admin;
+			minimum_time = max_t(ktime_t, minimum_time, admin->base_time);
 			sched_changed = true;
 			continue;
 		}
-- 
2.43.0

