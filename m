From: Fedor Truntsev <ftruncev@gmail.com>
Date: Sat, 02 Jan 2027 07:01:35 -0600
Subject: [PATCH v2] sched_ext: avoid non-atomic full-mask writes to
 idle_smts
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-scx-idle-smt-atomic-v2-1-6607ce06a0d6@gmail.com>
X-B4-Tracking: v=1; b=H4sIAC71OGsC/32NQQqDMBBFryKz7pRkSo3tqvcoLjSOOmCMJBIs4
 t2beoAu34P//g6Rg3CEZ7FD4CRR/JyBLgXYsZkHRukyAykySivCaLesJsboVmxW78SiZiqNepD
 h9g55uQTuZTur7zrzKHH14XOeJP2z/3tJo8auKqvWUmf76vYaXCPT1XoH9XEcX98zezm2AAAA
To: tj@kernel.org, changwoo@igalia.com, void@manifault.com, 
 arighi@nvidia.com
Cc: mingo@redhat.com, sched-ext@lists.linux.dev, peterz@infradead.org, 
 linux-kernel@vger.kernel.org, Fedor Truntsev <ftruncev@gmail.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798894894; l=5821;
 i=ftruncev@gmail.com; s=20270101; h=from:subject:message-id;
 bh=2gbXLaIQUAn+cx6RbE9Hlq3i+I0RLjNH3Lte+dYxVwo=;
 b=DgyG2k+vAz8tUZubDcO9Xd4eqb1USkVTIQ7S/PynZogsFCvxGu+K3gqQjyAuGkWFjuZULU1Tc
 ze+DuqSBKYNA7cgTaPNx0Qd9UKUcBQwzw05lACMLlN8USBKlwFXa3iT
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

Replace the non-atomic full-mask operations with word-coalesced
test-before-write atomic_long_or() / atomic_long_andnot() helpers that
touch only non-zero words of cpu_smt_mask(cpu) (plus @cpu's own bit in
scx_idle_clear_smt() for the offline sibling case). Each core updates
all of its siblings in a word with at most one atomic RMW, unrelated
cores' words and cachelines are never written, lost updates across
independent cores are eliminated, and waking a second SMT sibling
becomes a read-only cache hit.

Compiled with W=1 (0 new warnings) on Linux 7.4.0 x86_64 with both
CONFIG_SCHED_SMT=y and CONFIG_SCHED_SMT=n.

Fixes: f0e1a0643a59 ("sched_ext: Implement BPF extensible scheduler class")
Signed-off-by: Fedor Truntsev <ftruncev@gmail.com>
---
Changes in v2:
- Coalesce sibling bit updates per non-zero word using READ_ONCE() +
  atomic_long_or() / atomic_long_andnot() instead of per-bit
  for_each_cpu() loops, avoiding repeated atomics and find_next_bit()
  scans on SMT2/SMT8 (suggested by Sashiko AI review).
- Add Fixes: f0e1a0643a59 ("sched_ext: Implement BPF extensible
  scheduler class").
- Link to v1: https://lore.kernel.org/r/20270102-scx-idle-smt-atomic-v1-1-d868bc2dcf83@gmail.com
---
 kernel/sched/ext/idle.c | 70 ++++++++++++++++++++++++++++++++++---------------
 1 file changed, 49 insertions(+), 21 deletions(-)

diff --git a/kernel/sched/ext/idle.c b/kernel/sched/ext/idle.c
index 1e7b26869..4b3213803 100644
--- a/kernel/sched/ext/idle.c
+++ b/kernel/sched/ext/idle.c
@@ -77,35 +77,63 @@ static int scx_cpu_node_if_enabled(int cpu)
 	return cpu_to_node(cpu);
 }
 
-static bool scx_idle_test_and_clear_cpu(int cpu)
+static void scx_idle_set_smt(struct cpumask *idle_smts,
+			     const struct cpumask *smt)
 {
-	int node = scx_cpu_node_if_enabled(cpu);
-	struct cpumask *idle_cpus = idle_cpumask(node)->cpu;
+	unsigned long *dst = cpumask_bits(idle_smts);
+	const unsigned long *src = cpumask_bits(smt);
+	unsigned int i, words = BITS_TO_LONGS(small_cpumask_bits);
 
-	/*
-	 * SMT mask should be cleared whether we can claim @cpu or not. The SMT
-	 * cluster is not wholly idle either way. This also prevents
-	 * scx_pick_idle_cpu() from getting caught in an infinite loop.
-	 */
-	if (sched_smt_active()) {
-		const struct cpumask *smt = cpu_smt_mask(cpu);
-		struct cpumask *idle_smts = idle_cpumask(node)->smt;
+	for (i = 0; i < words; i++) {
+		unsigned long mask = src[i];
+
+		if (!mask)
+			continue;
+		if ((READ_ONCE(dst[i]) & mask) != mask)
+			atomic_long_or(mask, (atomic_long_t *)&dst[i]);
+	}
+}
+
+static void scx_idle_clear_smt(struct cpumask *idle_smts,
+			       const struct cpumask *smt, int cpu)
+{
+	unsigned long *dst = cpumask_bits(idle_smts);
+	const unsigned long *src = cpumask_bits(smt);
+	unsigned int i, words = BITS_TO_LONGS(small_cpumask_bits);
+	unsigned int cpu_word = BIT_WORD(cpu);
+	unsigned long cpu_bit = BIT_MASK(cpu);
+
+	for (i = 0; i < words; i++) {
+		unsigned long mask = src[i];
 
 		/*
 		 * If offline, @cpu is not its own sibling and
 		 * scx_pick_idle_cpu() can get caught in an infinite loop as
 		 * @cpu is never cleared from the idle SMT mask. Ensure that
 		 * @cpu is eventually cleared.
-		 *
-		 * NOTE: Use cpumask_intersects() and cpumask_test_cpu() to
-		 * reduce memory writes, which may help alleviate cache
-		 * coherence pressure.
 		 */
-		if (cpumask_intersects(smt, idle_smts))
-			cpumask_andnot(idle_smts, idle_smts, smt);
-		else if (cpumask_test_cpu(cpu, idle_smts))
-			__cpumask_clear_cpu(cpu, idle_smts);
+		if (i == cpu_word)
+			mask |= cpu_bit;
+		if (!mask)
+			continue;
+		if (READ_ONCE(dst[i]) & mask)
+			atomic_long_andnot(mask, (atomic_long_t *)&dst[i]);
 	}
+}
+
+static bool scx_idle_test_and_clear_cpu(int cpu)
+{
+	int node = scx_cpu_node_if_enabled(cpu);
+	struct cpumask *idle_cpus = idle_cpumask(node)->cpu;
+
+	/*
+	 * SMT mask should be cleared whether we can claim @cpu or not. The SMT
+	 * cluster is not wholly idle either way. This also prevents
+	 * scx_pick_idle_cpu() from getting caught in an infinite loop.
+	 */
+	if (sched_smt_active())
+		scx_idle_clear_smt(idle_cpumask(node)->smt,
+				   cpu_smt_mask(cpu), cpu);
 
 	return cpumask_test_and_clear_cpu(cpu, idle_cpus);
 }
@@ -736,9 +764,9 @@ static void update_builtin_idle(int cpu, bool idle)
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

