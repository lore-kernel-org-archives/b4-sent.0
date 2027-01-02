From: Fedor Truntsev <ftruncev@gmail.com>
Date: Sat, 02 Jan 2027 00:24:17 -0600
Subject: [PATCH 1/2] cgroup/cpuset: cache nr_effective_cpus in struct
 cpuset
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-sched-cpuset-concur-shares-v1-1-efd55f4441c5@gmail.com>
References: <20270102-sched-cpuset-concur-shares-v1-0-efd55f4441c5@gmail.com>
In-Reply-To: <20270102-sched-cpuset-concur-shares-v1-0-efd55f4441c5@gmail.com>
To: tj@kernel.org, peterz@infradead.org, longman@redhat.com, 
 mingo@redhat.com
Cc: hannes@cmpxchg.org, mkoutny@suse.com, vincent.guittot@linaro.org, 
 juri.lelli@redhat.com, linux-kernel@vger.kernel.org, kprateek.nayak@amd.com, 
 cgroups@vger.kernel.org, Ridong Chen <ridong.chen@linux.dev>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798871056; l=6430;
 i=ftruncev@gmail.com; s=20270101; h=from:subject:message-id;
 bh=3gJLmvu2+ioD6WEfFZj9RvLup7hZFSjDM0NUyCBDKQQ=;
 b=MKwpS4u80HoI9Z0wLW6XltEbGlsViRhW/TgV4dJ8JMftQ8wTrWFxdwsLDXbW6QV0taGgCEK5z
 bAS6dVi+7dJCxwqzxg0P3I/tmZbttpse/wchqV4mz+zI6vNvjzrSYU3
X-Developer-Key: i=ftruncev@gmail.com; a=ed25519;
 pk=gOiF6ZDBg7UvEnd2gP8u7/MWbBAQrRWPdd7GOrA51t4=
X-Endpoint-Received: by B4 Relay for ftruncev@gmail.com/20270101 with auth_id=2089
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

cpuset_num_cpus() is invoked on the scheduler hot path under rq->lock
with IRQs disabled via calc_concur_shares() -> tg_cpus() (and also by
scx_bpf_cgroup_nr_cpus()). Currently, on every call it reads
num_online_cpus(), chases cs->effective_cpus (an extra offstack heap
allocation on CONFIG_CPUMASK_OFFSTACK=y server kernels), and executes
out-of-line cpumask_weight() scanning O(NR_CPUS) bitmap words. Reading
multi-word cs->effective_cpus without callback_lock also races with
concurrent cpumask_copy() updates.

Cache the effective CPU count in cs->nr_effective_cpus, updated via
WRITE_ONCE(cs->nr_effective_cpus, cpumask_weight(cs->effective_cpus)) at
all 11 effective_cpus write sites (9 in cpuset.c and 2 in cpuset-v1.c,
all holding callback_lock or running during __init). In
cpuset_num_cpus(), read READ_ONCE(cs->nr_effective_cpus) in O(1) and
move num_online_cpus() to the fallback path.

Signed-off-by: Fedor Truntsev <ftruncev@gmail.com>
---
 kernel/cgroup/cpuset-internal.h |  6 ++++++
 kernel/cgroup/cpuset-v1.c       |  2 ++
 kernel/cgroup/cpuset.c          | 18 +++++++++++++-----
 3 files changed, 21 insertions(+), 5 deletions(-)

diff --git a/kernel/cgroup/cpuset-internal.h b/kernel/cgroup/cpuset-internal.h
index 84a67bfea..780b418c1 100644
--- a/kernel/cgroup/cpuset-internal.h
+++ b/kernel/cgroup/cpuset-internal.h
@@ -106,6 +106,7 @@ struct cpuset {
 	/* effective CPUs and Memory Nodes allow to tasks */
 	cpumask_var_t effective_cpus;
 	nodemask_t effective_mems;
+	int nr_effective_cpus;
 
 	/*
 	 * Exclusive CPUs dedicated to current cgroup (default hierarchy only)
@@ -269,6 +270,11 @@ static inline bool cpuset_is_populated(struct cpuset *cs)
 	return cgroup_is_populated(cs->css.cgroup);
 }
 
+static inline void cpuset_update_nr_effective_cpus(struct cpuset *cs)
+{
+	WRITE_ONCE(cs->nr_effective_cpus, cpumask_weight(cs->effective_cpus));
+}
+
 /**
  * cpuset_for_each_child - traverse online children of a cpuset
  * @child_cs: loop cursor pointing to the current child
diff --git a/kernel/cgroup/cpuset-v1.c b/kernel/cgroup/cpuset-v1.c
index babea80f3..03e0de279 100644
--- a/kernel/cgroup/cpuset-v1.c
+++ b/kernel/cgroup/cpuset-v1.c
@@ -286,6 +286,7 @@ void cpuset1_hotplug_update_tasks(struct cpuset *cs,
 	cpuset_callback_lock_irq();
 	cpumask_copy(cs->cpus_allowed, new_cpus);
 	cpumask_copy(cs->effective_cpus, new_cpus);
+	cpuset_update_nr_effective_cpus(cs);
 	cs->mems_allowed = *new_mems;
 	cs->effective_mems = *new_mems;
 	cpuset_callback_unlock_irq();
@@ -637,6 +638,7 @@ void cpuset1_online_css(struct cgroup_subsys_state *css)
 	cs->effective_mems = parent->mems_allowed;
 	cpumask_copy(cs->cpus_allowed, parent->cpus_allowed);
 	cpumask_copy(cs->effective_cpus, parent->cpus_allowed);
+	cpuset_update_nr_effective_cpus(cs);
 	cpuset_callback_unlock_irq();
 }
 
diff --git a/kernel/cgroup/cpuset.c b/kernel/cgroup/cpuset.c
index 8a27edef4..9ef2b5840 100644
--- a/kernel/cgroup/cpuset.c
+++ b/kernel/cgroup/cpuset.c
@@ -1199,6 +1199,7 @@ static void reset_partition_data(struct cpuset *cs)
 
 	if (!cpumask_and(cs->effective_cpus, parent->effective_cpus, cs->cpus_allowed))
 		cpumask_copy(cs->effective_cpus, parent->effective_cpus);
+	cpuset_update_nr_effective_cpus(cs);
 }
 
 static inline bool is_remote_partition(struct cpuset *cs)
@@ -1279,6 +1280,7 @@ static void partition_xcpus_add(int new_prs, struct cpuset *parent,
 	isolated_cpus_update(new_prs, xcpus);
 
 	cpumask_andnot(parent->effective_cpus, parent->effective_cpus, xcpus);
+	cpuset_update_nr_effective_cpus(parent);
 }
 
 /*
@@ -1309,6 +1311,7 @@ static void partition_xcpus_del(int old_prs, struct cpuset *parent,
 
 	cpumask_or(parent->effective_cpus, parent->effective_cpus, xcpus);
 	cpumask_and(parent->effective_cpus, parent->effective_cpus, cpu_active_mask);
+	cpuset_update_nr_effective_cpus(parent);
 }
 
 /*
@@ -2353,6 +2356,7 @@ static void update_cpumasks_hier(struct cpuset *cs, struct tmpmasks *tmp,
 
 		spin_lock_irq(&callback_lock);
 		cpumask_copy(cp->effective_cpus, tmp->new_cpus);
+		cpuset_update_nr_effective_cpus(cp);
 		cp->partition_root_state = new_prs;
 		/*
 		 * Need to compute effective_xcpus if either exclusive_cpus
@@ -3703,6 +3707,7 @@ static int cpuset_css_online(struct cgroup_subsys_state *css)
 	spin_lock_irq(&callback_lock);
 	if (is_in_v2_mode()) {
 		cpumask_copy(cs->effective_cpus, parent->effective_cpus);
+		cpuset_update_nr_effective_cpus(cs);
 		cs->effective_mems = parent->effective_mems;
 	}
 	spin_unlock_irq(&callback_lock);
@@ -3913,6 +3918,7 @@ int __init cpuset_init(void)
 	cpumask_setall(top_cpuset.cpus_allowed);
 	nodes_setall(top_cpuset.mems_allowed);
 	cpumask_setall(top_cpuset.effective_cpus);
+	cpuset_update_nr_effective_cpus(&top_cpuset);
 	cpumask_setall(top_cpuset.effective_xcpus);
 	cpumask_setall(top_cpuset.exclusive_cpus);
 	nodes_setall(top_cpuset.effective_mems);
@@ -3942,6 +3948,7 @@ hotplug_update_tasks(struct cpuset *cs,
 
 	spin_lock_irq(&callback_lock);
 	cpumask_copy(cs->effective_cpus, new_cpus);
+	cpuset_update_nr_effective_cpus(cs);
 	cs->effective_mems = *new_mems;
 	spin_unlock_irq(&callback_lock);
 
@@ -4107,6 +4114,7 @@ static void cpuset_handle_hotplug(void)
 			}
 		}
 		cpumask_copy(top_cpuset.effective_cpus, &new_cpus);
+		cpuset_update_nr_effective_cpus(&top_cpuset);
 		spin_unlock_irq(&callback_lock);
 		/* we don't mess with cpumasks of tasks in top_cpuset */
 	}
@@ -4202,6 +4210,7 @@ void __init cpuset_init_smp(void)
 	top_cpuset.old_mems_allowed = top_cpuset.mems_allowed;
 
 	cpumask_copy(top_cpuset.effective_cpus, cpu_active_mask);
+	cpuset_update_nr_effective_cpus(&top_cpuset);
 	top_cpuset.effective_mems = node_states[N_MEMORY];
 
 	hotplug_node_notifier(cpuset_track_online_nodes, CPUSET_CALLBACK_PRI);
@@ -4329,17 +4338,16 @@ bool cpuset_cpus_allowed_fallback(struct task_struct *tsk)
  */
 int cpuset_num_cpus(struct cgroup *cgrp)
 {
-	int nr = num_online_cpus();
-	struct cpuset *cs;
-
 	if (cpuset_v2()) {
+		struct cpuset *cs;
+
 		guard(rcu)();
 		cs = css_cs(cgroup_e_css(cgrp, &cpuset_cgrp_subsys));
 		if (cs)
-			nr = cpumask_weight(cs->effective_cpus);
+			return READ_ONCE(cs->nr_effective_cpus);
 	}
 
-	return nr;
+	return num_online_cpus();
 }
 
 void __init cpuset_init_current_mems_allowed(void)

-- 
2.43.0

