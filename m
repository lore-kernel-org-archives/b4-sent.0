From: Fedor Truntsev <ftruncev@gmail.com>
Date: Sat, 02 Jan 2027 05:57:29 -0600
Subject: [PATCH] sched_ext: avoid non-atomic full-mask writes to idle_smts
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-scx-idle-smt-atomic-v1-1-d868bc2dcf83@gmail.com>
X-B4-Tracking: v=1; b=H4sIACjmOGsC/x2MQQqAMAzAviI9W9gKOvQr4kFn1YJTWUWE4d8dH
 hNIEihHYYW2SBD5FpVjz2DLAvw67AujTJmBDDljDaH6J6uNUcOFw3UE8WiZamcacjxWkMsz8iz
 Pf+369/0Aiaw2DmUAAAA=
To: changwoo@igalia.com, tj@kernel.org, void@manifault.com, 
 arighi@nvidia.com
Cc: mingo@redhat.com, sched-ext@lists.linux.dev, 
 linux-kernel@vger.kernel.org, peterz@infradead.org, 
 Fedor Truntsev <ftruncev@gmail.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798891048; l=4396;
 i=ftruncev@gmail.com; s=20270101; h=from:subject:message-id;
 bh=l5rCys32AuSQM1myjN4bvgccNP189Pc6Fee/Mo7WiMM=;
 b=tWkrGl6CCyG79SOx2l6FlLJyjqUt1LV5PgzJwKAPJ1L0l4lQriRsKcdw/43MWnNUb0Mv7n1nf
 2i/3gyMAtLNA1mcYC/P+TWn6ooZDiUAxeXGYtN3LHsZ2I1yu7qUoqQj
X-Developer-Key: i=ftruncev@gmail.com; a=ed25519;
 pk=gOiF6ZDBg7UvEnd2gP8u7/MWbBAQrRWPdd7GOrA51t4=
X-Endpoint-Received: by B4 Relay for ftruncev@gmail.com/20270101 with auth_id=2089
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Both update_builtin_idle() and scx_idle_test_and_clear_cpu() update the
shared per-node idle_smts cpumask using non-atomic cpumask_or(),
cpumask_andnot(), and __cpumask_clear_cpu() without holding any lock.

Because cpumask_or() and cpumask_andnot() run non-atomic
read-modify-write loops across all BITS_TO_LONGS(nr_cpumask_bits) words
of idle_smts -- including words where cpu_smt_mask(cpu) has no bits
set -- this causes two issues on SMT systems:

1. Concurrent updates from unrelated physical cores race non-atomically
   on shared words (and across words where smt[k] == 0), allowing one
   CPU's non-atomic writeback of old | 0 or old & ~0 to silently lose
   an unrelated core's idle_smts update and triggering KCSAN races.
2. Every idle/busy transition dirties every cacheline of idle_smts
   regardless of nr_cpu_ids, and update_builtin_idle(cpu, false)
   rewrites the entire mask even when the first sibling already cleared
   the core's bits.

Replace the non-atomic full-mask operations with per-sibling
test-before-write atomic cpumask_set_cpu() / cpumask_clear_cpu()
helpers, preserving the offline @cpu fallback in scx_idle_clear_smt().
Unrelated cores' bits and cachelines are never written, lost updates
across independent cores are eliminated, and waking a second SMT
sibling becomes a read-only cache hit.

Compiled with W=1 (0 new warnings) on Linux 7.4.0 x86_64 with both
CONFIG_SCHED_SMT=y and CONFIG_SCHED_SMT=n.

Signed-off-by: Fedor Truntsev <ftruncev@gmail.com>
---
 kernel/sched/ext/idle.c | 55 ++++++++++++++++++++++++++++++-------------------
 1 file changed, 34 insertions(+), 21 deletions(-)

diff --git a/kernel/sched/ext/idle.c b/kernel/sched/ext/idle.c
index 1e7b26869..eaa3fe509 100644
--- a/kernel/sched/ext/idle.c
+++ b/kernel/sched/ext/idle.c
@@ -77,6 +77,35 @@ static int scx_cpu_node_if_enabled(int cpu)
 	return cpu_to_node(cpu);
 }
 
+static void scx_idle_set_smt(struct cpumask *idle_smts,
+			     const struct cpumask *smt)
+{
+	int i;
+
+	for_each_cpu(i, smt) {
+		if (!cpumask_test_cpu(i, idle_smts))
+			cpumask_set_cpu(i, idle_smts);
+	}
+}
+
+static void scx_idle_clear_smt(struct cpumask *idle_smts,
+			       const struct cpumask *smt, int cpu)
+{
+	int i;
+
+	for_each_cpu(i, smt) {
+		if (cpumask_test_cpu(i, idle_smts))
+			cpumask_clear_cpu(i, idle_smts);
+	}
+	/*
+	 * If offline, @cpu is not its own sibling and scx_pick_idle_cpu() can
+	 * get caught in an infinite loop as @cpu is never cleared from the
+	 * idle SMT mask. Ensure that @cpu is eventually cleared.
+	 */
+	if (cpumask_test_cpu(cpu, idle_smts))
+		cpumask_clear_cpu(cpu, idle_smts);
+}
+
 static bool scx_idle_test_and_clear_cpu(int cpu)
 {
 	int node = scx_cpu_node_if_enabled(cpu);
@@ -87,25 +116,9 @@ static bool scx_idle_test_and_clear_cpu(int cpu)
 	 * cluster is not wholly idle either way. This also prevents
 	 * scx_pick_idle_cpu() from getting caught in an infinite loop.
 	 */
-	if (sched_smt_active()) {
-		const struct cpumask *smt = cpu_smt_mask(cpu);
-		struct cpumask *idle_smts = idle_cpumask(node)->smt;
-
-		/*
-		 * If offline, @cpu is not its own sibling and
-		 * scx_pick_idle_cpu() can get caught in an infinite loop as
-		 * @cpu is never cleared from the idle SMT mask. Ensure that
-		 * @cpu is eventually cleared.
-		 *
-		 * NOTE: Use cpumask_intersects() and cpumask_test_cpu() to
-		 * reduce memory writes, which may help alleviate cache
-		 * coherence pressure.
-		 */
-		if (cpumask_intersects(smt, idle_smts))
-			cpumask_andnot(idle_smts, idle_smts, smt);
-		else if (cpumask_test_cpu(cpu, idle_smts))
-			__cpumask_clear_cpu(cpu, idle_smts);
-	}
+	if (sched_smt_active())
+		scx_idle_clear_smt(idle_cpumask(node)->smt,
+				   cpu_smt_mask(cpu), cpu);
 
 	return cpumask_test_and_clear_cpu(cpu, idle_cpus);
 }
@@ -736,9 +749,9 @@ static void update_builtin_idle(int cpu, bool idle)
 			 */
 			if (!cpumask_subset(smt, idle_cpus))
 				return;
-			cpumask_or(idle_smts, idle_smts, smt);
+			scx_idle_set_smt(idle_smts, smt);
 		} else {
-			cpumask_andnot(idle_smts, idle_smts, smt);
+			scx_idle_clear_smt(idle_smts, smt, cpu);
 		}
 	}
 }

---
base-commit: 4282ca8931bb8199f569bb2bb46752b22b6b31f4
change-id: 20270102-scx-idle-smt-atomic-1e2670927eb5

Best regards,
-- 
Fedor Truntsev <ftruncev@gmail.com>

