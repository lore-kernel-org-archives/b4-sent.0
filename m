From: Fedor Truntsev <ftruncev@gmail.com>
Date: Sat, 02 Jan 2027 00:24:25 -0600
Subject: [PATCH] sched/cache: short-circuit account_mm_sched() when
 unassigned
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-sched-cache-unassigned-fastpath-v1-1-d7c2af5d83f3@gmail.com>
X-B4-Tracking: v=1; b=H4sIABiYOGsC/x2NywqDQAxFf0WybmAeaIu/UrpIx4yTzSgTKwXx3
 w2uDucs7j1AuQkrjN0BjXdRWaqJf3SQCtWZUSZzCC48nXcBNRWeMJEBf5VUZa4WMum20lZw6Ik
 4+vx9RQZbWRtn+d8P7895XvoHGIhxAAAA
To: peterz@infradead.org, mingo@redhat.com
Cc: yu.c.chen@intel.com, kprateek.nayak@amd.com, juri.lelli@redhat.com, 
 tim.c.chen@linux.intel.com, linux-kernel@vger.kernel.org, 
 vincent.guittot@linaro.org
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798871064; l=1815;
 i=ftruncev@gmail.com; s=20270101; h=from:subject:message-id;
 bh=iNNfszAcY7Zykzt9VCaaNT7Fb/CrK+tORAe1aTlHJZc=;
 b=iojnttDeYaZHKy/klS1jtaUHmK6xP7nyjoA6TTjWTOKL3W9gCiaZL7dfKE14MiYoXncWnWGJu
 DrmWjh2OYhIAG04SM3tf9NWdF38S3lMWskRQw7V9wTzo500BTUSAR+N
X-Developer-Key: i=ftruncev@gmail.com; a=ed25519;
 pk=gOiF6ZDBg7UvEnd2gP8u7/MWbBAQrRWPdd7GOrA51t4=
X-Endpoint-Received: by B4 Relay for ftruncev@gmail.com/20270101 with auth_id=2089
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On every update_se() / update_curr(), account_mm_sched() currently
evaluates invalid_llc_nr() and exceed_llc_capacity() (which enters RCU
and reads cpu_rq(cpu)->sd->llc_bytes and grp->footprint) before checking
if (READ_ONCE(grp->cpu) != -1).

When grp->cpu is already -1 (the common state for single-threaded
processes and groups not assigned a preferred LLC), the entire
invalidation condition is a no-op. Check READ_ONCE(grp->cpu) != -1 first
to skip the epoch, thread-count, and LLC-capacity checks on the hot path.

Signed-off-by: Fedor Truntsev <ftruncev@gmail.com>
---
sched/cache: short-circuit account_mm_sched() when grp->cpu == -1
---
 kernel/sched/fair.c | 11 +++++------
 1 file changed, 5 insertions(+), 6 deletions(-)

diff --git a/kernel/sched/fair.c b/kernel/sched/fair.c
index 580df9545..9d821d380 100644
--- a/kernel/sched/fair.c
+++ b/kernel/sched/fair.c
@@ -1920,12 +1920,11 @@ void account_mm_sched(struct rq *rq, struct task_struct *p, s64 delta_exec)
 	 * If this process hasn't hit task_cache_work() for a while invalidate
 	 * its preferred state.
 	 */
-	if ((long)(epoch - READ_ONCE(grp->epoch)) > llc_epoch_affinity_timeout ||
-	    invalid_llc_nr(grp, p, cpu_of(rq)) ||
-	    exceed_llc_capacity(grp, cpu_of(rq))) {
-		if (READ_ONCE(grp->cpu) != -1)
-			WRITE_ONCE(grp->cpu, -1);
-	}
+	if (READ_ONCE(grp->cpu) != -1 &&
+	    ((long)(epoch - READ_ONCE(grp->epoch)) > llc_epoch_affinity_timeout ||
+	     invalid_llc_nr(grp, p, cpu_of(rq)) ||
+	     exceed_llc_capacity(grp, cpu_of(rq))))
+		WRITE_ONCE(grp->cpu, -1);
 
 	mm_sched_llc = get_pref_llc(p, grp);
 

---
base-commit: 4282ca8931bb8199f569bb2bb46752b22b6b31f4
change-id: 20270102-sched-cache-unassigned-fastpath-65aae31fb83e

Best regards,
-- 
Fedor Truntsev <ftruncev@gmail.com>

