From: Florent Carli <fcarli@gmail.com>
Date: Mon, 07 Dec 2026 15:12:39 +0100
Subject: [PATCH net v2] veth: disable preemption between the NAPI mark and
 its wake-up
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-veth-napi-rt-v2-1-8f018a24ae21@gmail.com>
X-B4-Tracking: v=1; b=H4sIANa+FmsC/1WNwQ6CMBBEf4Xs2TVtxSKc/A/DocIWNpFC2qbRE
 P7dpvHi8c1k3uwQyDMF6KodPCUOvLoM6lTBMBs3EfKYGZRQWipxwURxRmc2Rh9R2lY3NzuSNDX
 kyebJ8rvoHuAoQp/DmUNc/adcJFmqn63+tyWJEoV6tkLY5ip0c58Ww6/zsC7QH8fxBbtgtPatA
 AAA
X-Change-ID: 20261203-veth-napi-rt-1f9678fde1a4
To: Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Sebastian Andrzej Siewior <bigeasy@linutronix.de>, 
 Clark Williams <clrkwllms@kernel.org>, Steven Rostedt <rostedt@goodmis.org>, 
 Alexei Starovoitov <ast@kernel.org>, Daniel Borkmann <daniel@iogearbox.net>, 
 Jesper Dangaard Brouer <hawk@kernel.org>, 
 John Fastabend <john.fastabend@gmail.com>, 
 Stanislav Fomichev <sdf@fomichev.me>
Cc: netdev@vger.kernel.org, linux-rt-devel@lists.linux.dev, 
 bpf@vger.kernel.org, Toshiaki Makita <toshiaki.makita1@gmail.com>, 
 stable@vger.kernel.org, Florent Carli <fcarli@gmail.com>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796652781; l=6661;
 i=fcarli@gmail.com; s=20261204; h=from:subject:message-id;
 bh=c4Sa5LTm2jzU47sJHlTdZa4dts3eBeJXwH2rLP7aLiE=;
 b=k9TrhwWRMqTD0xJgxHvEkKZNbjzA0gHcEWs5upFRuNNkRjs5TyswD+fEjHHGF3v//nfbE9XUR
 zNGaiybxOfmCFa4rYusblalmgFaQlAjLNywpV+68YLCyxi9zh0lQvck
X-Developer-Key: i=fcarli@gmail.com; a=ed25519;
 pk=LtXAbmnVRRI6IWayDMMvVruZ5HRJ3iDEu1u1zxGXq1Q=
X-Endpoint-Received: by B4 Relay for fcarli@gmail.com/20261204 with auth_id=1740
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On PREEMPT_RT the callers of __veth_xdp_flush() are preemptible: the
BH-disabled sections of the transmit path leave preemption enabled
there. A producer can be preempted after napi_schedule_prep() has
marked the peer's NAPI as scheduled, before __napi_schedule() wakes it
up. Every later producer then sees rx_notify_masked or
NAPI_STATE_SCHED set, queues its packet in the ptr_ring and returns.
When the peer runs threaded NAPI, its thread then sleeps until the
preempted producer runs again. The other producers do not block on a
lock, so priority inheritance cannot shorten the wait.

A low priority producer can thus hold the packets of every higher
priority producer of the same veth for as long as it stays preempted.
Keeping RT and non-RT traffic on separate interfaces helps and leaves
a case open: a packet that reaches the veth through the per-CPU backlog
is transmitted by the task that runs NET_RX on that CPU, which can be
an ordinary task even when the packet comes from an RT one.

We traced this on a real machine, with periodic packets delivered
through a veth whose peer runs threaded NAPI to a real-time reader on
an isolated CPU, and a nice 19 test sender: the sender was preempted
for 4.33 ms, the peer's NAPI thread was not woken during that time,
then was woken 4 us after the sender ran again and polled 23 packets at
once.

Mark and wake with preemption disabled. preempt_disable_nested() does
it on PREEMPT_RT only; elsewhere the callers already run with BH, and
so preemption, disabled. __napi_schedule() takes raw locks only and
masks interrupts itself, so it is fine to call with preemption
disabled on PREEMPT_RT.

This covers threaded NAPI. Without it, __napi_schedule() leaves the
poll to the softirq of the producer's CPU, which normally runs when the
producer leaves its BH-disabled section: a preemption anywhere in that
section can still hold the packets of the other producers.

Reproducer, in a PREEMPT_RT guest of this tree (4 vCPUs, each on its
own host CPU): a veth pair, the peer with GRO on and threaded NAPI,
its thread SCHED_FIFO 50 on CPU 2; a SCHED_FIFO 50 task sends a
timestamped packet every 250 us from CPU 1; a nice 19 task sends
100k packets/s on the same veth from CPU 3, where a SCHED_FIFO 10 task
runs in bursts; a SCHED_FIFO 60 packet socket reader on the peer
measures the delay of each periodic packet.

Each kernel ran on two sets of host CPUs, 600 s (2.4M periodic
packets) per burst length. Packets delayed over 1 ms on set A / set B,
and the worst delay:

  bursts             before                     after
  1 ms every 1.2 ms  98 / 102, max 2.3 ms       0 / 93 (*), max 0.64 ms
  4 ms every 5 ms    2105 / 2024, max 4.1 ms    0 / 0, max 0.74 ms
  10 ms every 12 ms  2241 / 2035, max 10.1 ms   0 / 0, max 0.62 ms

(*) all in a single stall of 24 ms, which was not traced.

To check the window itself, the test kernels also took a parameter
that delays 50 us between napi_schedule_prep() and __napi_schedule()
(not part of this patch). With the 1 ms bursts, over 480000 packets:
29671 over 1 ms before, none (max 0.58 ms) after. With the delay and no
bursts, both stayed under 0.31 ms.

Tested on this tree: the reproducer above with PREEMPT_RT, and
tools/testing/selftests/net/veth.sh in a 4-vCPU guest with PREEMPT_RT
and without it (PREEMPT, PROVE_LOCKING, DEBUG_PREEMPT): all 60 checks
pass. Without PREEMPT_RT, packets sent through dev_queue_xmit(),
dev_direct_xmit(), pktgen, a tc redirect, XDP redirect and XDP_TX raise
no lockdep warning either.

Fixes: 948d4f214fde ("veth: Add driver XDP")
Cc: stable@vger.kernel.org # 6.12.x
Signed-off-by: Florent Carli <fcarli@gmail.com>
---
Notes (not part of the commit message):

- Guest runs with the patch showed rare stalls of 13 to 24 ms, including
  the one in the table. Two of them were traced: a vCPU showed no
  activity for that time, which points to the host.
- v1 was also tested on the system where we hit this: the Debian 7.3.4
  PREEMPT_RT kernel with only veth.ko rebuilt, and a nice 19 task
  sending 2000 packets/s through the same veth as the periodic packets.
  Without the patch: 6 late (3 over 3 ms) and 2 lost periodic packets in
  30 min, the first after 14 min. With it: none in 60 min.
- The reproducer (a small C program and the scripts that build and boot
  the guest) can be posted if useful.
- The analysis, the reproducer and this patch were prepared with an AI
  coding assistant (Claude); I reviewed and tested them and stand by
  them.
---
Changes in v2:
- Use preempt_disable_nested() (Sebastian).
- Limit the comment and the commit message to threaded NAPI, where the
  patch helps (Sashiko review, Sebastian).
- Drop the veth_poll() hunk: with threaded NAPI the thread re-schedules
  itself, so a preemption there only delays its own NAPI (Sashiko
  review). The helper goes with it.
- Cc stable from 6.12 on: PREEMPT_RT cannot be enabled on x86 before,
  and preempt_disable_nested() does not exist before 6.1.
- Explain why separate RT and non-RT interfaces leave a case open
  (Sebastian's question).
- Also tested without PREEMPT_RT, with lockdep and DEBUG_PREEMPT,
  through eight transmit paths (Sebastian's question about a
  preemptible ndo_start_xmit).
- New numbers: in the reproducer, the bursts no longer keep one fixed
  phase against the nice 19 sender.
- Link to v1: https://lore.kernel.org/r/20261204-veth-napi-rt-v1-1-02b900f75067@gmail.com
---
 drivers/net/veth.c | 7 +++++++
 1 file changed, 7 insertions(+)

diff --git a/drivers/net/veth.c b/drivers/net/veth.c
index faa837acea7b7ec14445ce54708bb4dd2b9d7fd7..05dcade3c02a353da27865a9cecb0cf255bc54d6 100644
--- a/drivers/net/veth.c
+++ b/drivers/net/veth.c
@@ -303,11 +303,18 @@ static void __veth_xdp_flush(struct veth_rq *rq)
 {
 	/* Write ptr_ring before reading rx_notify_masked */
 	smp_mb();
+	/* Once napi_schedule_prep() has marked the NAPI, the other producers
+	 * leave the wake-up to this caller. On PREEMPT_RT the callers are
+	 * preemptible: with threaded NAPI, a preemption here would hold the
+	 * wake-up back for all of them.
+	 */
+	preempt_disable_nested();
 	if (!READ_ONCE(rq->rx_notify_masked) &&
 	    napi_schedule_prep(&rq->xdp_napi)) {
 		WRITE_ONCE(rq->rx_notify_masked, true);
 		__napi_schedule(&rq->xdp_napi);
 	}
+	preempt_enable_nested();
 }
 
 static int veth_xdp_rx(struct veth_rq *rq, struct sk_buff *skb)

---
base-commit: 90ae4042bd9f35a9098d14b1a12a43df9b326e2b
change-id: 20261203-veth-napi-rt-1f9678fde1a4

Best regards,
-- 
Florent Carli <fcarli@gmail.com>

