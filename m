From: Pavee Zheng <pavee.zheng@gmail.com>
Subject: [PATCH 0/2] sched_ext: Fix two lockdep-invisible fork/hotplug
 deadlocks
Date: Mon, 21 Dec 2026 18:29:32 +0800
Message-Id: <20261221-patch-fix-kern4-scx-fork-hotplug-deadlock-v1-0-69cfb2ec7e8f@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXNQQ7CIBCF4as0s3YSGQ0mXsW4oMO0IA0QoKZJ0
 7uLuvwW7/07VCleKtyHHYq8ffUpdqjTAOxMnAW97QY6k1ZECrNp7HDyGwYp8YqVN5xSCehSy8s
 6oxVjl8QBrVL6RprVhQz0v1ykz36tx/Pvuo4v4fYNwHF8APYGlcyNAAAA
X-Change-ID: 20261221-patch-fix-kern4-scx-fork-hotplug-deadlock-d116726c132a
To: Tejun Heo <tj@kernel.org>, David Vernet <void@manifault.com>, 
 Andrea Righi <arighi@nvidia.com>, Changwoo Min <changwoo@igalia.com>, 
 Ingo Molnar <mingo@redhat.com>, Peter Zijlstra <peterz@infradead.org>
Cc: Juri Lelli <juri.lelli@redhat.com>, 
 Vincent Guittot <vincent.guittot@linaro.org>, 
 Dietmar Eggemann <dietmar.eggemann@arm.com>, 
 Steven Rostedt <rostedt@goodmis.org>, Ben Segall <bsegall@google.com>, 
 Mel Gorman <mgorman@suse.de>, Valentin Schneider <vschneid@redhat.com>, 
 K Prateek Nayak <kprateek.nayak@amd.com>, 
 Cheng-Yang Chou <yphbchou0911@gmail.com>, 
 Andrew Morton <akpm@linux-foundation.org>, 
 David Hildenbrand <david@kernel.org>, Lorenzo Stoakes <ljs@kernel.org>, 
 "Liam R. Howlett" <liam@infradead.org>, Vlastimil Babka <vbabka@kernel.org>, 
 Mike Rapoport <rppt@kernel.org>, Suren Baghdasaryan <surenb@google.com>, 
 Michal Hocko <mhocko@suse.com>, Kees Cook <kees@kernel.org>, 
 sched-ext@lists.linux.dev, linux-kernel@vger.kernel.org, 
 bpf@vger.kernel.org, linux-mm@kvack.org, 
 Pavee Zheng <pavee.zheng@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797848976; l=3493;
 i=pavee.zheng@gmail.com; s=20261203; h=from:subject:message-id;
 bh=4sklmT1tTo6BvpTcrkYhaFl2JZTjUmwFCMmt9Wqqykg=;
 b=2ZP5VJgIm9xOdqUJZ68O7xG4r69sacapah/yCNZdS8X1V6t5sSuHjUP4r4Pi+xMKT6RtqxqIL
 pYZo0mQPct6Cow7V0ouuAz15At14e0/LNNKRha2PRY/e28k4eaVmm0R
X-Developer-Key: i=pavee.zheng@gmail.com; a=ed25519;
 pk=tKWX/JHvHgKJscWsVefc3+t39eSysVDI8/ZkQl1Rlyo=
X-Endpoint-Received: by B4 Relay for pavee.zheng@gmail.com/20261203 with auth_id=1729
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This 2-patch series fixes two lockdep-invisible deadlocks in sched_ext
between scx_fork_rwsem, CPU hotplug (kthreadd creation via completion),
and cgroup_mutex:

1. Patch 1 moves static_branch_enable(&__scx_tid_to_task_enabled) out of
   the scx_fork_rwsem write section in scx_root_enable_workfn() so
   static_branch_enable() -> cpus_read_lock() cannot deadlock against
   _cpu_up() -> kthread_create_on_cpu() -> kthreadd -> scx_pre_fork().
   Keeping the static key avoids adding any acquire load to fork, exit,
   or scx_bpf_tid_to_task(), while tolerating -EEXIST in the initial
   enable task walk handles concurrent scx_post_fork() inserts cleanly.

2. Patch 2 defers scx_pre_fork() from sched_fork() to
   sched_cgroup_fork() (re-evaluating p->sched_class under
   CONFIG_SCHED_CLASS_EXT, scx_fork_rwsem, and p->pi_lock) and reorders
   all four sched_ext writer paths (root/sub enable and disable) to take
   scx_cgroup_lock() before percpu_down_write(&scx_fork_rwsem). This
   eliminates the 4-thread deadlock involving scx_fork_rwsem,
   cgroup_mutex, cpus_read_lock(), and kthreadd, and also closes the
   window where scx_root_disable() called scx_cgroup_exit() before
   excluding forks.

Based on tj/sched_ext.git for-next (31f4eeaf9b7b); verified clean
against current for-next (b9029d4fb8e6) with no overlapping changes.

An AI coding assistant helped audit the locking paths, prepare the
patches and commit messages, and run the container build and QEMU
verification.

Verification (Debian 12 arm64 container, gcc 12.2.0, clang 14.0.6,
pahole v1.24, qemu-system-aarch64):
- W=1 build matrix (0 warnings in touched files):
  - full (CONFIG_SCHED_CLASS_EXT=y, EXT_GROUP_SCHED=y, EXT_SUB_SCHED=y)
  - CONFIG_SCHED_CLASS_EXT=n
  - CONFIG_CGROUPS=n with CONFIG_SCHED_CLASS_EXT=y
  - CONFIG_EXT_GROUP_SCHED=n with CONFIG_EXT_SUB_SCHED=y
- Object inspection of kernel/sched/build_policy.o: confirmed
  __scx_tid_to_task_enabled remains in __jump_table and scx_post_fork()
  and sched_ext_dead() emit a single jump-label branch with no acquire
  load.
- arm64 QEMU runtime stress test (4 CPUs, CONFIG_PROVE_LOCKING=y,
  CONFIG_LOCKDEP=y, CONFIG_DEBUG_ATOMIC_SLEEP=y, CONFIG_DETECT_HUNG_TASK=y,
  CONFIG_JUMP_LABEL=y): loaded and attached/detached a sched_ext BPF
  scheduler with SCX_OPS_TID_TO_TASK, init_task, cgroup_init, and
  cgroup_exit 20 times while concurrently running 87 CPU offline/online
  cycles, 311 forks, 313 clone3(CLONE_INTO_CGROUP) calls, and 314
  cgroup.procs migrations: 0 deadlocks, 0 lockdep warnings, 0 hung
  tasks, /proc/sys/kernel/tainted == 0.
- Scope limitation: CONFIG_EXT_SUB_SCHED sub-scheduler paths were
  compile-tested and lock-order audited, but not attached at runtime
  because arm64 BPF JIT does not yet support private stacks.

---
Pavee Zheng (2):
      sched_ext: Enable __scx_tid_to_task_enabled outside scx_fork_rwsem
      sched_ext: Order scx_cgroup_lock() before scx_fork_rwsem

 kernel/fork.c          | 14 +++++++----
 kernel/sched/core.c    | 27 ++++++++++++++--------
 kernel/sched/ext/ext.c | 63 ++++++++++++++++++++++++++++++--------------------
 kernel/sched/ext/sub.c | 10 ++++----
 kernel/sched/ext/sub.h |  2 +-
 5 files changed, 70 insertions(+), 46 deletions(-)
---
base-commit: 31f4eeaf9b7bc78f210475a551e7d61840514c03
change-id: 20261221-patch-fix-kern4-scx-fork-hotplug-deadlock-d116726c132a

Best regards,
--  
Pavee Zheng <pavee.zheng@gmail.com>

