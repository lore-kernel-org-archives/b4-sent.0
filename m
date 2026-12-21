From: Sergio <alb@metnir.com>
Date: Mon, 21 Dec 2026 17:42:16 +0100
Subject: [PATCH mptcp-net] mptcp: pm: fix ADD_ADDR timer marked done while
 re-armed
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-mptcp-pm-add-addr-timer-done-v1-1-bdf5072c3267@metnir.com>
X-B4-Tracking: v=1; b=H4sIAOdWKWsC/yWMzQrCMBAGX6Xs2YUmUIu+injIz6fdQ9KwCVIof
 fdGPcxhDjM7Vaig0n3YSfGRKmvuYi4DhcXlN1hid7KjvRprDafSQuGS2MX4RblJgnJcM9jdvDd
 +DH6eQH1RFC/ZfvsH/cuMRs/jOAGCpBEaeQAAAA==
X-Change-ID: 20261221-mptcp-pm-add-addr-timer-done-a9bb1b0cb75e
To: MPTCP Linux <mptcp@lists.linux.dev>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797871336; l=4232;
 i=alb@metnir.com; s=20261221; h=from:subject:message-id;
 bh=4hGBpM4fh6puCA6XiTWFc95wVe2tABZErwzCzv78X/8=;
 b=z6G5UMCLduWLa3zHlsfevkPjrmZGVSCNuhmjjY+WrO6RHPbowVSjZF9N7biaUu43NMgahdA7b
 Sb9QFsXZ8SrChJHJ4mmKWCscNMXSwHJkfHVmYuePooKrOy8Rt3wlu4f
X-Developer-Key: i=alb@metnir.com; a=ed25519;
 pk=dXizx3Wsse1mcDLbGQg73Tc0SyLFq2vvVdxXfCLxtKg=
X-Endpoint-Received: by B4 Relay for alb@metnir.com/20261221 with auth_id=1948
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The ADD_ADDR retransmission timer handler sets entry->timer_done when
it does not reschedule the timer, so that
mptcp_pm_free_announced_list() can skip sk_stop_timer_sync() for it.

With the userspace PM, mptcp_pm_announced_alloc() can re-arm the timer
of an address that is already announced: under pm.lock, it clears
timer_done and calls sk_reset_timer(). The handler sets timer_done
without pm.lock, so nothing orders its store against that re-arm. The
re-arm can run after the timer was dequeued and before the handler
takes the socket lock, or, for a msk in TCP_CLOSE, while the handler
runs, since that path does not look at sock_owned_by_user(). In both
cases the timer ends up queued with timer_done set, and
mptcp_pm_free_announced_list() frees the entry without stopping it:

  BUG: KASAN: slab-use-after-free in __run_timers+0x820/0x880
  Write of size 8 at addr ffff888003fd9738 by task poc/103

  Allocated by task 105:
   mptcp_pm_announced_alloc
   mptcp_pm_nl_announce_doit
   genl_family_rcv_msg_doit

  Last potentially related work creation:
   kvfree_call_rcu
   mptcp_pm_destroy
   mptcp_destroy
   __mptcp_destroy_sock
   __mptcp_close

  The buggy address is located 56 bytes inside of
   freed 128-byte region [ffff888003fd9700, ffff888003fd9780)

Set timer_done under pm.lock, and only when the timer is not pending.
The handler and the re-arm are then serialised: either the handler
marks the timer as done before the re-arm clears the flag, or it finds
the timer pending and leaves the flag alone. Checking
sock_owned_by_user() before the TCP_CLOSE test would not be enough,
because the re-arm can complete before the handler takes the socket
lock.

This issue was found with an LLM-based code research harness. The
reproducer and this fix were written with its assistance, and the fix
was tested with the reproducer on a KASAN kernel.

Fixes: b7b9a4615697 ("mptcp: pm: ADD_ADDR rtx: free sk if last")
Cc: stable@vger.kernel.org
Signed-off-by: Sergio <alb@metnir.com>
---
Tested on 64d0b2eb8742, x86_64, under QEMU TCG. With KASAN, the
reproducer no longer triggers the report (2731 attempts in 200 s; it
did within 300 before). With PROVE_LOCKING, DEBUG_ATOMIC_SLEEP,
DEBUG_OBJECTS_TIMERS and DEBUG_OBJECTS_FREE, and a test-only mdelay()
before bh_lock_sock() in the handler to place the re-arm there: without
the fix debugobjects reports "free active object ... timer_list" for
the entry in each round, with it nothing is reported and
userspace_pm.sh passes. mptcp_join.sh was not run.

Two things I was not sure about:

- mptcp_pm_free_announced_list() still reads timer_done without
  pm.lock. I think it is safe once the entry is off anno_list, but KCSAN
  may report it. I left it alone to keep the fix small: tell me if you
  want READ_ONCE()/WRITE_ONCE() in this patch.

- I could not find how the handler's final sock_put() can end up in
  mptcp_pm_free_announced_list() on mainline: I only see it called from
  mptcp_destroy() and mptcp_disconnect(). If it cannot, would you rather
  drop timer_done and always stop the timer synchronously there?

I have not prepared backports for the stable trees.
---
 net/mptcp/pm.c | 11 ++++++++---
 1 file changed, 8 insertions(+), 3 deletions(-)

diff --git a/net/mptcp/pm.c b/net/mptcp/pm.c
index 1d114e3b3284dddadc00e51dd47f074f713a9089..860ac277a15211a725b5850e1b72cb6d38d28564 100644
--- a/net/mptcp/pm.c
+++ b/net/mptcp/pm.c
@@ -425,11 +425,16 @@ static void mptcp_pm_add_addr_timer(struct timer_list *timer)
 		mptcp_pm_subflow_established(msk);
 
 out:
-	if (timeout)
+	if (timeout) {
 		sk_reset_timer(sk, timer, jiffies + timeout);
-	else
+	} else {
 		/* if sock_put calls sk_free: avoid waiting for this timer */
-		entry->timer_done = true;
+		spin_lock_bh(&msk->pm.lock);
+		/* the userspace PM can re-arm the timer under pm.lock */
+		if (!timer_pending(timer))
+			entry->timer_done = true;
+		spin_unlock_bh(&msk->pm.lock);
+	}
 	bh_unlock_sock(sk);
 	sock_put(sk);
 }

---
base-commit: 7c657fa227573077d60ca007b67e6f68fdac426e
change-id: 20261221-mptcp-pm-add-addr-timer-done-a9bb1b0cb75e

Best regards,
-- 
Sergio <alb@metnir.com>

