From: Fedor Truntsev <ftruncev@gmail.com>
Date: Fri, 01 Jan 2027 22:42:14 -0600
Subject: [PATCH v2] sched/cache: fix hardirq spinlock stampede and
 backwards epoch in task_tick_cache()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-sched-cache-tick-fix-v2-1-022d08ffe272@gmail.com>
X-B4-Tracking: v=1; b=H4sIACaAOGsC/x2MQQqAMAwEv1JyNpBWpeBXxEOpqQZBpRURin83e
 BpmYLdC4SxcYDAVMt9S5NhVXGMgrmFfGGVWB0fOkyWLJa48YwwKvCRumOTBPgTq2jb1nhLo9My
 s+b8dp/f9APnJ1itmAAAA
To: peterz@infradead.org, mingo@redhat.com
Cc: yu.c.chen@intel.com, juri.lelli@redhat.com, 
 linux-kernel@vger.kernel.org, tim.c.chen@linux.intel.com, 
 vincent.guittot@linaro.org, kprateek.nayak@amd.com
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798864934; l=3914;
 i=ftruncev@gmail.com; s=20270101; h=from:subject:message-id;
 bh=uhS2khCm5s9TrIrZlaSY4Qo6qKyM9/ndiwx0KwS5bEI=;
 b=SplTYDY4IxHs5YBOz1aLrk/E1HvFb+PYTlS3MZoQkOiDM0gpEYWyeJ3iY9XFHaWQhyWzUFDem
 eSmptUhWhuoB+Mi38riu4S5fhyWg9Bdd2tnafzFfBDxMgcMouRM495l
X-Developer-Key: i=ftruncev@gmail.com; a=ed25519;
 pk=gOiF6ZDBg7UvEnd2gP8u7/MWbBAQrRWPdd7GOrA51t4=
X-Endpoint-Received: by B4 Relay for ftruncev@gmail.com/20270101 with auth_id=2089
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In task_tick_cache(), the lockless epoch check:

    if (time_after_eq(grp->epoch, epoch))
        return;

is followed by acquiring raw_spin_lock(&grp->lock) in hardirq context
without re-checking time_after_eq(grp->epoch, epoch) inside the lock.
Because p->cache_work is per-task, when an N-thread process crosses an
epoch boundary across multiple CPUs simultaneously:

1. All N CPUs fail the lockless check, serialize on grp->lock in hardirq
   scheduler_tick(), and all N queue task_work_add(TWA_RESUME) only for
   N-1 threads to lose the try_cmpxchg(&grp->next_scan) race in
   task_cache_work().
2. A delayed CPU carrying an older rq->cpu_epoch that enters the lock
   after another CPU already advanced grp->epoch overwrites grp->epoch
   backwards, contradicting the "avoid moving backwards" invariant.

Because grp->lock has no other users in the kernel, remove it and claim
the epoch update locklessly with a monotonic try_cmpxchg(&grp->epoch,
...) loop after checking work->next == work and !(p->flags & PF_EXITING)
so a task that cannot queue cache_work never consumes the epoch for its
siblings.

Compiled with W=1 (0 warnings) and boot-tested on Linux 7.4.0 x86_64 KVM
with CONFIG_SCHED_CACHE=y and CONFIG_PROVE_LOCKING=y (0 warnings).

Fixes: 28f9c0e0a0b9 ("sched/cache: Decouple sched_cache_group from mm to fix UAF")
Signed-off-by: Fedor Truntsev <ftruncev@gmail.com>
---
Changes since v1:
- Resend via b4 to prevent Gmail line-wrapping of diff hunk headers.
---
 include/linux/sched.h |  1 -
 kernel/sched/fair.c   | 25 +++++++++++++++----------
 2 files changed, 15 insertions(+), 11 deletions(-)

diff --git a/include/linux/sched.h b/include/linux/sched.h
index 7c056528e..9537eaec6 100644
--- a/include/linux/sched.h
+++ b/include/linux/sched.h
@@ -2398,7 +2398,6 @@ struct sched_cache_time {
 
 struct sched_cache_group {
 	struct sched_cache_time __percpu *pcpu_sched;
-	raw_spinlock_t lock;
 	unsigned long epoch;
 	u64 nr_running_avg;
 	unsigned long next_scan;
diff --git a/kernel/sched/fair.c b/kernel/sched/fair.c
index 580df9545..99f629ba7 100644
--- a/kernel/sched/fair.c
+++ b/kernel/sched/fair.c
@@ -1639,7 +1639,6 @@ int mm_init_sched(struct mm_struct *mm,
 		epoch = rq->cpu_epoch;
 	}
 
-	raw_spin_lock_init(&grp->lock);
 	grp->epoch = epoch;
 	grp->cpu = -1;
 	grp->next_scan = jiffies;
@@ -1942,7 +1941,7 @@ static void task_tick_cache(struct rq *rq, struct task_struct *p)
 {
 	struct sched_cache_group *grp = rcu_dereference_all(p->sched_cache_grp);
 	struct callback_head *work = &p->cache_work;
-	unsigned long epoch;
+	unsigned long epoch, grp_epoch;
 
 	if (!sched_cache_enabled())
 		return;
@@ -1951,17 +1950,23 @@ static void task_tick_cache(struct rq *rq, struct task_struct *p)
 	    !grp->pcpu_sched)
 		return;
 
-	epoch = rq->cpu_epoch;
-	/* avoid moving backwards */
-	if (time_after_eq(grp->epoch, epoch))
+	/*
+	 * Check work availability before advancing grp->epoch so a thread with
+	 * pending cache_work (or exiting) cannot consume the epoch and starve
+	 * siblings from scheduling task_cache_work().
+	 */
+	if (work->next != work || (p->flags & PF_EXITING))
 		return;
 
-	guard(raw_spinlock)(&grp->lock);
+	epoch = READ_ONCE(rq->cpu_epoch);
+	grp_epoch = READ_ONCE(grp->epoch);
+	do {
+		/* Avoid moving backwards and allow only one thread per epoch. */
+		if (time_after_eq(grp_epoch, epoch))
+			return;
+	} while (!try_cmpxchg(&grp->epoch, &grp_epoch, epoch));
 
-	if (work->next == work) {
-		task_work_add(p, work, TWA_RESUME);
-		WRITE_ONCE(grp->epoch, epoch);
-	}
+	task_work_add(p, work, TWA_RESUME);
 }
 
 static inline void update_avg_scale(u64 *avg, u64 sample)

---
base-commit: 4282ca8931bb8199f569bb2bb46752b22b6b31f4
change-id: 20270101-sched-cache-tick-fix-5aa0433f570f

Best regards,
-- 
Fedor Truntsev <ftruncev@gmail.com>

