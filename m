MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-sched-taprio-v5-v5-1-8a39f53715c0@certik.com>
X-B4-Tracking: v=1; b=H4sIAJoOMWsC/yWMQQrCMBBFr1Jm7UAaqIJXEReTZGJGJCmZWITSu
 5vo8j3+fzsoV2GF67RD5U1USu6wnCbwifKDUUJnsMaeZ2svqD5xwEZrlYLbgjOxd9G4OJOB/lo
 rR/n8ijfI3OD+l/p2T/ZttMbMkTK6StmnoZRzaKW8cHg4ji95YQMrmAAAAA==
X-Change-ID: 20261227-sched-taprio-v5-1aecbf0bf1a0
From: Dickson Wu <dickson.wu@certik.com>
Date: Sun, 27 Dec 2026 13:13:44 +0000
Subject: [PATCH net v5] net/sched: taprio: check the usable txtime window
To: netdev@vger.kernel.org
Cc: vinicius.gomes@intel.com, jhs@mojatatu.com, jiri@resnulli.us, 
 davem@davemloft.net, edumazet@kernel.org, kuba@kernel.org, 
 pabeni@redhat.com, willemb@google.com, horms@kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798377114; l=5681;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=MiAx36tZbUpcaXqCXs4V7+gwukdOYunWQPTbZNjy9FI=;
 b=PxlRvkoKQbyaNdkiJ32OfLP5g3nfOj+AQMuP0/xEddSQgiuyHkJ7GQbjIrCYGYwRCizwPMXdn
 Gm9TfZvKFnMAYXt/9838Eep3yYIitYes2WaAUFe56wvH70a0sOo8ke4
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In txtime-assist mode, find_entry_to_transmit() compares a packet's
transmission time with the configured entry interval. A single open
entry of 2 ms with an explicit 1 ms cycle-time has only a 1 ms usable
window. A packet needing 1.2 ms passes the entry check, then
get_packet_txtime() retries the short window indefinitely while holding
the qdisc lock. In a guest, the unpatched send did not return before an
8 s watchdog.

Stop the search at the cycle boundary and require a positive usable
window long enough for the packet. Keep the configured entry interval
as a second limit. Pass one duration from the caller so a link speed
change cannot make the search and retry disagree. Use an unsigned
difference to avoid signed overflow across extreme time endpoints.

When no oper entry fits and an admin schedule is pending, try that
schedule from its base time. Also clamp the search time to the admin
base when an existing candidate causes a switch; searching admin with
an earlier time can make its first window appear one cycle too long.

This does not search for a packet that fits only an extended final
oper cycle. Such a packet now drops, even if the unpatched kernel
would eventually transmit it. The bounded search avoids projecting
an absolute admin handover deadline into a later cycle. Packets that
fit the pending admin schedule can still be transmitted there.

An unprivileged user can trigger the lockup in a user and network
namespace with one packet.

A reproducer is available on request.

This bug was found and the fix prepared with AI coding tools (OpenAI Codex
agents, with review by Claude).

Fixes: 4cfd5779bd6e ("taprio: Add support for txtime-assist mode")
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
Changes in v5:
- With a pending admin schedule, try it instead of dropping a packet that
  fits no oper entry.
- Clamp the search time to the admin base on both switch paths.
- Use an unsigned difference for the window length.
- Give an example schedule, and state that a packet fitting only the
  extended final oper cycle now drops.
- v4: https://lore.kernel.org/r/20261223-sched-taprio-v4-v4-1-9bd59cd70801@certik.com

 net/sched/sch_taprio.c | 27 +++++++++++++++++++--------
 1 file changed, 19 insertions(+), 8 deletions(-)

diff --git a/net/sched/sch_taprio.c b/net/sched/sch_taprio.c
index 9902a87c28fa..dc7a00f511d9 100644
--- a/net/sched/sch_taprio.c
+++ b/net/sched/sch_taprio.c
@@ -355,19 +355,18 @@ static struct sched_entry *find_entry_to_transmit(struct sk_buff *skb,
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
 	s32 cycle_elapsed;
 	int tc, n;
 
 	tc = netdev_get_prio_tc_map(dev, skb->priority);
-	packet_transmit_time = length_to_duration(q, qdisc_pkt_len(skb));
 
 	*interval_start = 0;
 	*interval_end = 0;
@@ -385,11 +384,15 @@ static struct sched_entry *find_entry_to_transmit(struct sk_buff *skb,
 		curr_intv_end = get_interval_end_time(sched, admin, entry,
 						      curr_intv_start);
 
-		if (ktime_after(curr_intv_start, cycle_end))
+		if (!ktime_before(curr_intv_start, cycle_end))
 			break;
 
 		if (!(entry->gate_mask & BIT(tc)) ||
-		    packet_transmit_time > entry->interval)
+		    packet_transmit_time > entry->interval ||
+		    !ktime_after(curr_intv_end, curr_intv_start) ||
+		    (packet_transmit_time >= 0 &&
+		     (u64)packet_transmit_time >
+		     (u64)curr_intv_end - (u64)curr_intv_start))
 			continue;
 
 		txtime = entry->next_txtime;
@@ -437,7 +440,8 @@ static bool is_valid_interval(struct sk_buff *skb, struct Qdisc *sch)
 	admin = rcu_dereference(q->admin_sched);
 
 	entry = find_entry_to_transmit(skb, sch, sched, admin, skb->tstamp,
-				       &interval_start, &interval_end, true);
+				       &interval_start, &interval_end,
+				       length_to_duration(q, qdisc_pkt_len(skb)), true);
 	rcu_read_unlock();
 
 	return entry;
@@ -512,7 +516,7 @@ static long get_packet_txtime(struct sk_buff *skb, struct Qdisc *sch)
 	rcu_read_lock();
 	admin = rcu_dereference(q->admin_sched);
 	sched = rcu_dereference(q->oper_sched);
-	if (admin && ktime_after(minimum_time, admin->base_time))
+	if (admin && !ktime_before(minimum_time, admin->base_time))
 		switch_schedules(q, &admin, &sched);
 
 	/* Until the schedule starts, all the queues are open */
@@ -530,8 +534,14 @@ static long get_packet_txtime(struct sk_buff *skb, struct Qdisc *sch)
 		entry = find_entry_to_transmit(skb, sch, sched, admin,
 					       minimum_time,
 					       &interval_start, &interval_end,
-					       false);
+					       packet_transmit_time, false);
 		if (!entry) {
+			if (admin && admin != sched) {
+				sched = admin;
+				minimum_time = max(minimum_time, admin->base_time);
+				sched_changed = true;
+				continue;
+			}
 			txtime = 0;
 			goto done;
 		}
@@ -543,6 +553,7 @@ static long get_packet_txtime(struct sk_buff *skb, struct Qdisc *sch)
 		if (admin && admin != sched &&
 		    ktime_after(txtime, admin->base_time)) {
 			sched = admin;
+			minimum_time = max(minimum_time, admin->base_time);
 			sched_changed = true;
 			continue;
 		}
-- 
2.43.0

