From: Fedor Truntsev <ftruncev@gmail.com>
Date: Sat, 02 Jan 2027 00:24:18 -0600
Subject: [PATCH 2/2] sched/fair: fast-path calc_concur_shares() for
 single-task groups
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-sched-cpuset-concur-shares-v1-2-efd55f4441c5@gmail.com>
References: <20270102-sched-cpuset-concur-shares-v1-0-efd55f4441c5@gmail.com>
In-Reply-To: <20270102-sched-cpuset-concur-shares-v1-0-efd55f4441c5@gmail.com>
To: tj@kernel.org, peterz@infradead.org, longman@redhat.com, 
 mingo@redhat.com
Cc: hannes@cmpxchg.org, mkoutny@suse.com, vincent.guittot@linaro.org, 
 juri.lelli@redhat.com, linux-kernel@vger.kernel.org, kprateek.nayak@amd.com, 
 cgroups@vger.kernel.org, Ridong Chen <ridong.chen@linux.dev>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798871056; l=1667;
 i=ftruncev@gmail.com; s=20270101; h=from:subject:message-id;
 bh=GP52Zf/tNFHMAp7Lf7uT+PTqQh2Pt2zintNjoRaTb0c=;
 b=jIe4R/u3Oi1c6iswfIv++DnyMCGMpdznIw3DnqbXfg92N3su4AZ3DQAFiTtNt/RVPZ+WzJHp6
 uGc5rMhDa1OAq+mi9MzU0EJpv316cRgwznavYeZhD6yIIcZZsm2xklr
X-Developer-Key: i=ftruncev@gmail.com; a=ed25519;
 pk=gOiF6ZDBg7UvEnd2gP8u7/MWbBAQrRWPdd7GOrA51t4=
X-Endpoint-Received: by B4 Relay for ftruncev@gmail.com/20270101 with auth_id=2089
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

calc_concur_shares() (the default calc_group_shares implementation) runs
under rq->lock with IRQs disabled on every enqueue, dequeue, and tick
for every ancestor task group in the hierarchy. Currently it computes
min(tg_tasks(tg), tg_cpus(tg)) unconditionally, even though both
tg_tasks() and tg_cpus() floor at 1 so min(1, tg_cpus(tg)) is always 1.

Skip tg_cpus(tg) whenever tg_tasks(tg) <= 1, and move num_online_cpus()
in tg_cpus() to the fallback branch when cpusets are disabled or the
cgroup pointer is NULL.

Signed-off-by: Fedor Truntsev <ftruncev@gmail.com>
---
 kernel/sched/fair.c | 13 +++++++++++--
 1 file changed, 11 insertions(+), 2 deletions(-)

diff --git a/kernel/sched/fair.c b/kernel/sched/fair.c
index 580df9545..9b381077b 100644
--- a/kernel/sched/fair.c
+++ b/kernel/sched/fair.c
@@ -5119,12 +5119,17 @@ static long __calc_smp_shares(struct cfs_rq *cfs_rq, long tg_shares, long shares
 
 static int tg_cpus(struct task_group *tg)
 {
-	int nr = num_online_cpus();
+	int nr;
 
 	if (cpusets_enabled()) {
 		struct cgroup *cgrp = tg->css.cgroup;
+
 		if (cgrp)
 			nr = cpuset_num_cpus(cgrp);
+		else
+			nr = num_online_cpus();
+	} else {
+		nr = num_online_cpus();
 	}
 
 	/*
@@ -5178,8 +5183,12 @@ static long calc_max_shares(struct cfs_rq *cfs_rq)
 static long calc_concur_shares(struct cfs_rq *cfs_rq)
 {
 	struct task_group *tg = cfs_rq->tg;
-	int nr = min(tg_tasks(tg), tg_cpus(tg));
+	int nr = tg_tasks(tg);
 	long tg_shares = READ_ONCE(tg->shares);
+
+	if (nr > 1)
+		nr = min(nr, tg_cpus(tg));
+
 	return __calc_smp_shares(cfs_rq, nr * tg_shares, nr * tg_shares);
 }
 

-- 
2.43.0

