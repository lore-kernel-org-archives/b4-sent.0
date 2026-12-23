MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-sched-taprio-v4-v4-1-9bd59cd70801@certik.com>
X-B4-Tracking: v=1; b=H4sIAFKVK2sC/yWMywrCMBBFf6XM2gFNYyH+irjIY2pGJCmZtAil/
 26iy3O49+wgVJgEbsMOhTYWzqmBPg3go01PQg6NQZ3VdFFqRPGRAla7FM64aSRtHM3maiY9Qns
 thWb+/Ip3SFTh8Zeyuhf52lt95qwQumKTj10JpVBzfmP3cBxfHaeYW5gAAAA=
X-Change-ID: 20261223-sched-taprio-v4-e49bef959643
From: Dickson Wu <dickson.wu@certik.com>
Date: Wed, 23 Dec 2026 09:35:44 +0000
Subject: [PATCH net v4] net/sched: taprio: check the usable txtime window
To: netdev@vger.kernel.org
Cc: vinicius.gomes@intel.com, jhs@mojatatu.com, jiri@resnulli.us, 
 davem@davemloft.net, edumazet@kernel.org, kuba@kernel.org, 
 pabeni@redhat.com, willemb@google.com, horms@kernel.org, 
 vedang.patel@intel.com
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798018386; l=4873;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=6LuDypM48xJ2po2plulxhyouzyLR7EYsez3DQ+RdbQg=;
 b=jWOCyYzyGkH3KzzCFcPDCcw+W1GKxA2C+SpfqPKYa1nr1RhRhdJYG/exAfpdgK6I0V3IMWow+
 JithAUvMIsFDmYtWL7Kog2jreSi0Jte7bO4dGIALAqA4wIMVOECifAR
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
search at the cycle boundary and compare the packet duration against
the positive usable window. Keep the configured interval as a second
limit: a cycle extension can make the computed window longer than the
entry, and accepting a longer packet can cross an admin handover. A
packet that fits no active entry takes the existing drop path.

A link speed change can make the search and retry loop disagree if
they compute the packet duration separately. Pass one duration from
the caller so both checks use the same value.

An unprivileged user can trigger the lockup in a user and network
namespace with one packet.

A reproducer is available on request.

This bug was found and the fix prepared with AI coding tools (OpenAI Codex
agents, with review by Claude).

Fixes: 4cfd5779bd6e ("taprio: Add support for txtime-assist mode")
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
Changes in v4:
- Keep the original bounded usable-window fix and one-duration check.
- Reject a nonpositive computed window before subtracting its endpoints.
- Retain the configured entry interval as an upper bound when an extension
  makes the computed window longer than the interval.
- Remove the admin fallback and extended-oper-cycle probe. Their far-future
  searches could run a very long retry loop and delay later packets sharing an
  entry. The unpatched net tip already drops packets which fit only those
  extended windows.
- Leave the projected-candidate limitation in the review's third example as
  it is on the unpatched tip; this patch does not add that path.
- v3: https://lore.kernel.org/r/20261218-sched-taprio-txtime-v3-1-ab3d6f3adc4d@certik.com
- v2: https://lore.kernel.org/r/20261210-sched-taprio-v2c-v2-1-7042eb1abe72@certik.com
- v1: https://lore.kernel.org/r/20261205-sched-taprio2-v1-1-09c11317bcad@certik.com

 net/sched/sch_taprio.c | 16 +++++++++-------
 1 file changed, 9 insertions(+), 7 deletions(-)

diff --git a/net/sched/sch_taprio.c b/net/sched/sch_taprio.c
index 9902a87c28fa..50788289e4c2 100644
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
@@ -385,11 +384,13 @@ static struct sched_entry *find_entry_to_transmit(struct sk_buff *skb,
 		curr_intv_end = get_interval_end_time(sched, admin, entry,
 						      curr_intv_start);
 
-		if (ktime_after(curr_intv_start, cycle_end))
+		if (!ktime_before(curr_intv_start, cycle_end))
 			break;
 
 		if (!(entry->gate_mask & BIT(tc)) ||
-		    packet_transmit_time > entry->interval)
+		    packet_transmit_time > entry->interval ||
+		    !ktime_after(curr_intv_end, curr_intv_start) ||
+		    packet_transmit_time > ktime_sub(curr_intv_end, curr_intv_start))
 			continue;
 
 		txtime = entry->next_txtime;
@@ -437,7 +438,8 @@ static bool is_valid_interval(struct sk_buff *skb, struct Qdisc *sch)
 	admin = rcu_dereference(q->admin_sched);
 
 	entry = find_entry_to_transmit(skb, sch, sched, admin, skb->tstamp,
-				       &interval_start, &interval_end, true);
+				       &interval_start, &interval_end,
+				       length_to_duration(q, qdisc_pkt_len(skb)), true);
 	rcu_read_unlock();
 
 	return entry;
@@ -530,7 +532,7 @@ static long get_packet_txtime(struct sk_buff *skb, struct Qdisc *sch)
 		entry = find_entry_to_transmit(skb, sch, sched, admin,
 					       minimum_time,
 					       &interval_start, &interval_end,
-					       false);
+					       packet_transmit_time, false);
 		if (!entry) {
 			txtime = 0;
 			goto done;
-- 
2.43.0
