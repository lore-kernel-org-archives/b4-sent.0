From: Dickson Wu <dickson.wu@certik.com>
Date: Sat, 12 Dec 2026 01:14:38 +0000
Subject: [PATCH 6.18.y 2/3] cgroup/cpuset: Fix incorrect effective_cpus bug
 in update_cpumasks_hier()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-cpuset-618-v1-2-0e68ba381677@certik.com>
References: <20261212-cpuset-618-v1-0-0e68ba381677@certik.com>
In-Reply-To: <20261212-cpuset-618-v1-0-0e68ba381677@certik.com>
To: stable@vger.kernel.org
Cc: Waiman Long <longman@redhat.com>, Tejun Heo <tj@kernel.org>, 
 Johannes Weiner <hannes@cmpxchg.org>, mkoutny@suse.com, 
 cgroups@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797038077; l=3438;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=83fA7b/qnzKNoRoJ6K0UuADvtgJbX527VK2HZl0W5P8=;
 b=urQ9Pd+17g2K/PGRdH46Xul/a6xqANHSOM1mCkDmmO9ObTUnOWP64WspZIQsNnRKnWOTIRv//
 nP0AM9wHvIyDFOrHzZNRBV1WUp9D4Q66RGttmv1WPfiGYYpmrxVRKIl
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Waiman Long <longman@redhat.com>

commit d3873b45bea4cc99d135922cdc89841164f33855 upstream.

With the introduction of cpuset.cpus.exclusive, the computation of
effective_cpus differs depending on if a cpuset is a valid partition
root or not.

In update_cpumasks_hier(), effective_cpus is computed early
to check if the current subtree can be skipped. Later on
update_parent_effective_cpumask() may be called which can change the
partition state from valid to invalid or vice versa. If the partition
state changes, the previously computed effective_cpus may no longer be
valid. Fix that by recomputing effective_cpus again when that happens.

Also add a new test case into test_cpuset_prs.sh to verify this change.

Fixes: e2ffe502ba45 ("cgroup/cpuset: Add cpuset.cpus.exclusive for v2")
Signed-off-by: Waiman Long <longman@redhat.com>
Reviewed-by: Guopeng Zhang <zhangguopeng@kylinos.cn>
Signed-off-by: Tejun Heo <tj@kernel.org>
[ adapted to 6.18.y: enable cpuset in ancestor matrix cgroups ]
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
Only the selftest matrix context differs (cpuset enabled in the
ancestor cgroups); the cpuset.c hunk is upstream's.

Tested on v6.18.67: a partition validity transition that leaves stale
effective_cpus on base is correct with this patch under QEMU/KVM.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.

 kernel/cgroup/cpuset.c                            | 10 ++++++++--
 tools/testing/selftests/cgroup/test_cpuset_prs.sh |  3 +++
 2 files changed, 11 insertions(+), 2 deletions(-)

diff --git a/kernel/cgroup/cpuset.c b/kernel/cgroup/cpuset.c
index e9c88e737c96b..44a5ba0480859 100644
--- a/kernel/cgroup/cpuset.c
+++ b/kernel/cgroup/cpuset.c
@@ -2452,10 +2452,16 @@ static void update_cpumasks_hier(struct cpuset *cs, struct tmpmasks *tmp,
 		if (update_parent) {
 			update_parent_effective_cpumask(cp, partcmd_update, NULL, tmp);
 			/*
-			 * The cpuset partition_root_state may become
-			 * invalid. Capture it.
+			 * Capture current partition_root_state as it may have
+			 * changed. Recompute effective cpumask if changed.
 			 */
 			new_prs = cp->partition_root_state;
+			if (new_prs != old_prs) {
+				if (new_prs > 0)
+					compute_partition_effective_cpumask(cp, tmp->new_cpus);
+				else
+					compute_effective_cpumask(tmp->new_cpus, cp, parent);
+			}
 		}
 
 		spin_lock_irq(&callback_lock);
diff --git a/tools/testing/selftests/cgroup/test_cpuset_prs.sh b/tools/testing/selftests/cgroup/test_cpuset_prs.sh
index 73ba95b83a4f1..5d70921aa5ab2 100755
--- a/tools/testing/selftests/cgroup/test_cpuset_prs.sh
+++ b/tools/testing/selftests/cgroup/test_cpuset_prs.sh
@@ -295,6 +295,9 @@ TEST_MATRIX=(
 	" C1-4:X2-4:S+ C2-4:X3-4:S+:P1 C3-4:X4:P2 \
 				   .      .      X5      .      .    0 A1:1-4|A2:2-4|A3:3-4 \
 								       A1:P0|A2:P-1|A3:P-2 ."
+	" C1-5:X3-5:S+:P2 C3-5:X4-5:S+:P2 C4-5:X5:P2 \
+				   .    X1-4     .       .      .    0 A1:1-3|A2:4|A3:4 \
+								       A1:P2|A2:P2|A3:P-2 1-4"
 	" C1-4:X2-4:S+ C1-4:X3-4:S+:P1 C3-4:X4:P2 \
 				   .      .      .      X1      .    0 A1:1-2|A2:3-4|A3:3-4 \
 								       A1:P0|A2:P1|A3:P-2 ."

-- 
2.43.0

