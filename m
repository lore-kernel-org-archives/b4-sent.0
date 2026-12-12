From: Dickson Wu <dickson.wu@certik.com>
Date: Sat, 12 Dec 2026 01:14:39 +0000
Subject: [PATCH 6.18.y 3/3] cgroup/cpuset: Don't access
 cpuset_cgrp_subsys.root in is_in_v2_mode()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-cpuset-618-v1-3-0e68ba381677@certik.com>
References: <20261212-cpuset-618-v1-0-0e68ba381677@certik.com>
In-Reply-To: <20261212-cpuset-618-v1-0-0e68ba381677@certik.com>
To: stable@vger.kernel.org
Cc: Waiman Long <longman@redhat.com>, Tejun Heo <tj@kernel.org>, 
 Johannes Weiner <hannes@cmpxchg.org>, mkoutny@suse.com, 
 cgroups@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797038077; l=3053;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=L4sMPnZAxv7P30eNx341uQd1H1rJRzyn58QYT1USb+U=;
 b=LSXBgOUnUVh91Idfj1G8OljLjqhPXCGsqWV/JtAFiYfpnj6dcDgj8MvBYz4m3sMdTmlw9Wngu
 2qkquXHlkqKC2plrMX3okRAlUJvXCNudLw4Oo0e8af29L4/vexzepmV
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Waiman Long <longman@redhat.com>

commit e06b678e3b4e12fdaa0b51a7a5a54abc5dbd6469 upstream.

After seeing the patch [1] to guard is_in_v2_mode() with RCU, it makes
me realize that is_in_v2_mode() may be called in a context where a new
cgroup filesystem is being rebound with stale cpuset_cgrp_subsys.root
pointer. Avoid this potential UaF situation by adding a new cpuset_v2_mode
flag which is set when the cpuset_v2_mode mount option is used. This
flag is written into only when cpuset_bind() is being called with a
stable cpuset_cgrp_subsys.root value. The is_in_v2_mode() helper is
modified to read the new cpuset_v2_mode flag instead of accessing
cpuset_cgrp_subsys.root directly.

[1] https://lore.kernel.org/lkml/20260929084124.626693-2-arighi@nvidia.com

Fixes: b8d1b8ee93df ("cpuset: Allow v2 behavior in v1 cgroup")
Signed-off-by: Waiman Long <longman@redhat.com>
Reviewed-by: Ridong Chen <ridong.chen@linux.dev>
Reviewed-by: Andrea Righi <arighi@nvidia.com>
Signed-off-by: Tejun Heo <tj@kernel.org>
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
The cached flag sits next to the other cpuset globals in 6.18.y; the
logic is upstream's.

Tested on v6.18.67: W=1 build of cpuset.o, boot under QEMU/KVM, cpuset
v1 mount with cpuset_v2_mode plus a later cgroup2 mount on base and
patched. The race itself was not reproduced.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.

 kernel/cgroup/cpuset.c | 11 +++++++++--
 1 file changed, 9 insertions(+), 2 deletions(-)

diff --git a/kernel/cgroup/cpuset.c b/kernel/cgroup/cpuset.c
index 44a5ba0480859..e9b258d41cbb0 100644
--- a/kernel/cgroup/cpuset.c
+++ b/kernel/cgroup/cpuset.c
@@ -88,6 +88,12 @@ static cpumask_var_t	isolated_cpus;
 static cpumask_var_t	boot_hk_cpus;
 static bool		have_boot_isolcpus;
 
+/*
+ * Set if "cpuset_v2_mode" mount option is used
+ * Cached at bind time and not lock protected; accessed via {READ,WRITE}_ONCE
+ */
+static bool		cpuset_v2_mode;
+
 /* List of remote partition root children */
 static struct list_head remote_children;
 
@@ -340,8 +346,7 @@ static inline bool cpuset_v2(void)
  */
 static inline bool is_in_v2_mode(void)
 {
-	return cpuset_v2() ||
-	      (cpuset_cgrp_subsys.root->flags & CGRP_ROOT_CPUSET_V2_MODE);
+	return cpuset_v2() || READ_ONCE(cpuset_v2_mode);
 }
 
 static inline bool cpuset_is_populated(struct cpuset *cs)
@@ -3952,6 +3957,8 @@ static void cpuset_bind(struct cgroup_subsys_state *root_css)
 	mutex_lock(&cpuset_mutex);
 	spin_lock_irq(&callback_lock);
 
+	WRITE_ONCE(cpuset_v2_mode,
+		   !!(cpuset_cgrp_subsys.root->flags & CGRP_ROOT_CPUSET_V2_MODE));
 	if (is_in_v2_mode()) {
 		cpumask_copy(top_cpuset.cpus_allowed, cpu_possible_mask);
 		cpumask_copy(top_cpuset.effective_xcpus, cpu_possible_mask);

-- 
2.43.0

