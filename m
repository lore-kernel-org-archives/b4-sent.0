From: Albert Ebbensgard <alb@metnir.com>
Date: Mon, 21 Dec 2026 19:20:19 +0100
Subject: [PATCH mptcp-net v2] mptcp: pm: ADD_ADDR rtx: always stop the
 timer before freeing
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-mptcp-pm-add-addr-timer-done-v2-1-bfd747eefb53@metnir.com>
X-B4-Tracking: v=1; b=H4sIAOJtKWsC/42NzQ6CMBCEX4Xs2TV0DRA9+R6GA20X2UN/0jZEQ
 3h3K76AhzlMZuabDTIn4Qy3ZoPEq2QJvho6NWCWyT8ZxVYP1FKviBS6WEzE6HCy9quERRwntME
 zTletlW6NHjqGioiJZ3kd+Af8lp4LjDVaJJeQ3sfxqo7Cfx+rQoXazl07kLlQP9wdFy/pbIKDc
 d/3Dyw9DTLUAAAA
X-Change-ID: 20261221-mptcp-pm-add-addr-timer-done-a9bb1b0cb75e
To: MPTCP Linux <mptcp@lists.linux.dev>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797877220; l=5350;
 i=alb@metnir.com; s=20261221; h=from:subject:message-id;
 bh=Ca/BDjhbB8gxpPf9useQg5A2VbhKOFGm+JOB/zd7dlM=;
 b=us/4zi0H0PNfMpUNPIinrquw/Fn5D5uBGI/Xx0bon9Ux5V2yMP0bkAyQ//gjuD1fmm2ptWd5w
 Ceod0nL64nvDY9y4klphjse6eTh1MrxYMDMScCON/sgwkyXwzcR3tGQ
X-Developer-Key: i=alb@metnir.com; a=ed25519;
 pk=dXizx3Wsse1mcDLbGQg73Tc0SyLFq2vvVdxXfCLxtKg=
X-Endpoint-Received: by B4 Relay for alb@metnir.com/20261221 with auth_id=1948
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mptcp_pm_free_announced_list() does not call sk_stop_timer_sync() for
an entry whose timer handler has set entry->timer_done. The flag was
added so that the handler's final sock_put() cannot end up waiting for
its own timer.

With the userspace PM, mptcp_pm_announced_alloc() can re-arm the timer
of an address that is already announced: under pm.lock, it clears
timer_done and calls sk_reset_timer(). The handler sets timer_done
without pm.lock, so nothing orders its store against that re-arm. The
re-arm can run after the timer was dequeued and before the handler
takes the socket lock, or, for a msk in TCP_CLOSE, while the handler
runs, since that path does not look at sock_owned_by_user(). In both
cases the timer ends up queued with timer_done set, and the entry is
freed without stopping it:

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

The flag is not needed here: sock_put() -> sk_free() -> __sk_destruct()
only calls sk->sk_destruct(), MPTCP does not set one, and
mptcp_pm_free_announced_list() is only reached through
mptcp_destroy_common(), from mptcp_destroy() and mptcp_disconnect().
The handler can then never end up waiting for its own timer. Remove
timer_done, and always stop the timer before the entry is freed.

5.15.y is different: mptcp_sock_destruct() still calls
mptcp_destroy_common() there, so the flag has to stay. That tree has no
userspace PM and is not affected by this issue.

This issue was found with an LLM-based code research harness. The
reproducer and this fix were written with its assistance. The fix was
tested on a KASAN kernel with the reproducer, and with a test-only
delay in the handler that forces the first ordering.

Fixes: b7b9a4615697 ("mptcp: pm: ADD_ADDR rtx: free sk if last")
Cc: stable@vger.kernel.org # v6.1+
Signed-off-by: Albert Ebbensgard <alb@metnir.com>
---
Tested on 64d0b2eb8742, x86_64, under QEMU TCG. With KASAN, the
reproducer no longer triggers the report (3047 attempts in 200 s; it
did within 300 before). With PROVE_LOCKING, DEBUG_ATOMIC_SLEEP,
DEBUG_OBJECTS_TIMERS and DEBUG_OBJECTS_FREE, and a test-only mdelay()
before bh_lock_sock() in the handler to place the re-arm there: without
the fix debugobjects reports "free active object ... timer_list" for
the entry in each round, with it nothing is reported and
userspace_pm.sh passes (run with -w 900: under TCG the script outlasts
its 300 s connections). mptcp_join.sh was not run.

v1 kept timer_done and set it under pm.lock, only when the timer was
not pending. If there is a reason to keep the flag here that I missed,
I can go back to that.

By reading the code only: 6.1.y, 6.6.y and 6.12.y set no sk_destruct
in protocol.c or subflow.c either, 5.15.y has mptcp_sock_destruct(). I
have not prepared backports for the stable trees.
---
Changes in v2:
- Remove timer_done and always stop the timer before the entry is
  freed, instead of setting the flag under pm.lock (Sashiko review, and
  the second question in v1's notes).
- New subject for that.
- Author and Signed-off-by carry my name: v1 went out under an alias.
- Link to v1: https://lore.kernel.org/r/20261221-mptcp-pm-add-addr-timer-done-v1-1-bdf5072c3267@metnir.com
---
 net/mptcp/pm.c | 8 +-------
 1 file changed, 1 insertion(+), 7 deletions(-)

diff --git a/net/mptcp/pm.c b/net/mptcp/pm.c
index 1d114e3b3284dddadc00e51dd47f074f713a9089..077076a3db98d283b137d5eca584f45cc48aafff 100644
--- a/net/mptcp/pm.c
+++ b/net/mptcp/pm.c
@@ -16,7 +16,6 @@ struct mptcp_pm_add_addr {
 	struct list_head	list;
 	struct mptcp_addr_info	addr;
 	u8			retrans_times;
-	bool			timer_done;
 	struct timer_list	timer;
 	struct mptcp_sock	*sock;
 	struct rcu_head		rcu;
@@ -427,9 +426,6 @@ static void mptcp_pm_add_addr_timer(struct timer_list *timer)
 out:
 	if (timeout)
 		sk_reset_timer(sk, timer, jiffies + timeout);
-	else
-		/* if sock_put calls sk_free: avoid waiting for this timer */
-		entry->timer_done = true;
 	bh_unlock_sock(sk);
 	sock_put(sk);
 }
@@ -466,7 +462,6 @@ bool mptcp_pm_announced_alloc(struct mptcp_sock *msk,
 	timer_setup(&add_entry->timer, mptcp_pm_add_addr_timer, 0);
 reset_timer:
 	add_entry->retrans_times = 0;
-	add_entry->timer_done = false;
 	timeout = mptcp_adjust_add_addr_timeout(msk);
 	if (timeout)
 		sk_reset_timer(sk, &add_entry->timer, jiffies + timeout);
@@ -487,8 +482,7 @@ static void mptcp_pm_free_announced_list(struct mptcp_sock *msk)
 	spin_unlock_bh(&msk->pm.lock);
 
 	list_for_each_entry_safe(entry, tmp, &free_list, list) {
-		if (!entry->timer_done)
-			sk_stop_timer_sync(sk, &entry->timer);
+		sk_stop_timer_sync(sk, &entry->timer);
 		kfree_rcu(entry, rcu);
 	}
 }

---
base-commit: 7c657fa227573077d60ca007b67e6f68fdac426e
change-id: 20261221-mptcp-pm-add-addr-timer-done-a9bb1b0cb75e

Best regards,
-- 
Albert Ebbensgard <alb@metnir.com>

