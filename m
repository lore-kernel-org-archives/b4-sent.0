From: Charlie Jenkins <charjenkins@tesla.com>
Date: Mon, 14 Dec 2026 19:44:09 -0800
Subject: [PATCH] arm64: traps: release die_lock before oops_exit()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-die_locks-v1-1-c73dc4f83c0c@tesla.com>
X-B4-Tracking: v=1; b=H4sIAIi3IGsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDQ2MD3ZTM1Pic/OTsYt1UI0tLQ0PDlGSDRBMloPqCotS0zAqwWdGxEH5
 xaVJWanIJyACl2loAnlVi6W0AAAA=
X-Change-ID: 20261130-die_locks-e299111dc0a4
To: Catalin Marinas <catalin.marinas@arm.com>, 
 Will Deacon <will@kernel.org>, Mark Rutland <mark.rutland@arm.com>, 
 Qiao Zhou <qiaozhou@asrmicro.com>
Cc: linux-arm-kernel@lists.infradead.org, 
 Charlie Jenkins <charjenkins@tesla.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797306254; l=1791;
 i=charjenkins@tesla.com; s=20261111; h=from:subject:message-id;
 bh=bC+w0ogkdz6HQMzuSAk/iDwJgR/VINeo84MBV7RfJe4=;
 b=2YHRIxAgfh8PpBzYoI/QyA3Uk2y7X0X8kgfaQNvH6TBNPOHMXeN8vZDg3Guy3VtJX3cSt/5GO
 sXiJBBIwp75ADugiZoggm02XENBnjpNk4d2k1YbhXP6+izhLAD2RjBO
X-Developer-Key: i=charjenkins@tesla.com; a=ed25519;
 pk=UcHY2MxMlGrG4OWEpbHAPZ2iB7xhVAktL8U7+7y1MhU=
X-Endpoint-Received: by B4 Relay for charjenkins@tesla.com/20261111 with auth_id=1484
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

die_lock serializes oops reporting so that concurrent oopses on
different CPUs do not interleave their __die() output. Commit
6f44a0bacb79 ("arm64: traps: disable irq in die()") extended the locked,
IRQs-off region to cover the panic() calls, which also moved oops_exit()
under die_lock.

oops_exit() runs the kmsg dumpers. If one of them takes a synchronous
exception, die() is re-entered on the same CPU and deadlocks on the
die_lock it already holds, with IRQs disabled. The original oops is
never dumped in this case.

Nothing in oops_exit() needs die_lock.

Drop die_lock after add_taint() and before oops_exit(), but keep IRQs
disabled until the end of die() so that panic() is still called with
IRQs off.

Fixes: 6f44a0bacb79 ("arm64: traps: disable irq in die()")
Signed-off-by: Charlie Jenkins <charjenkins@tesla.com>
---
 arch/arm64/kernel/traps.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/arch/arm64/kernel/traps.c b/arch/arm64/kernel/traps.c
index d6391ab20db38..409c99331e9c0 100644
--- a/arch/arm64/kernel/traps.c
+++ b/arch/arm64/kernel/traps.c
@@ -221,6 +221,7 @@ void die(const char *str, struct pt_regs *regs, long err)
 
 	bust_spinlocks(0);
 	add_taint(TAINT_DIE, LOCKDEP_NOW_UNRELIABLE);
+	raw_spin_unlock(&die_lock);
 	oops_exit();
 
 	if (in_interrupt())
@@ -228,7 +229,7 @@ void die(const char *str, struct pt_regs *regs, long err)
 	if (panic_on_oops)
 		panic("%s: Fatal exception", str);
 
-	raw_spin_unlock_irqrestore(&die_lock, flags);
+	local_irq_restore(flags);
 
 	if (ret != NOTIFY_STOP)
 		make_task_dead(SIGSEGV);

---
base-commit: fe6ff8d5d675c01793b9f051d16055dd4aa75244
change-id: 20261130-die_locks-e299111dc0a4

Best regards,
--  
Charlie Jenkins <charjenkins@tesla.com>

