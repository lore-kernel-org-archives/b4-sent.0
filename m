From: Fedor Truntsev <ftruncev@gmail.com>
Subject: [PATCH 0/2] cgroup/cpuset, sched/fair: cache nr_effective_cpus and
 fast-path calc_concur_shares()
Date: Sat, 02 Jan 2027 00:24:16 -0600
Message-Id: <20270102-sched-cpuset-concur-shares-v1-0-efd55f4441c5@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIABCYOGsC/x3MQQqDMBAF0KvIrDuQRKWlVyldhPFrZhNlphZBv
 HtDl2/zTnKYwunZnWT4qutaG+KtIym5LmCdmimFdA8xJHYpmFi23fFhWavsxl6ywXkY8pgR+/4
 xJmrBZpj1+Oev93X9ABiOV7dsAAAA
To: tj@kernel.org, peterz@infradead.org, longman@redhat.com, 
 mingo@redhat.com
Cc: hannes@cmpxchg.org, mkoutny@suse.com, vincent.guittot@linaro.org, 
 juri.lelli@redhat.com, linux-kernel@vger.kernel.org, kprateek.nayak@amd.com, 
 cgroups@vger.kernel.org, Ridong Chen <ridong.chen@linux.dev>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798871056; l=1537;
 i=ftruncev@gmail.com; s=20270101; h=from:subject:message-id;
 bh=4dQTn9mzDKL68U6u3V807Lagwj5bpeffOJw9v7XyMXI=;
 b=vXkDQ9F09RkYwJEz328CDsRmC0ZXPtdWfRwb3Zi8/Ha3FgYbtnCfwG23fxabUSdME7Z0Wkbq2
 Bq8brk022e3CjmZMNJl2swoUijQOHiRx3r0CW60G4lQm/7pCY4OYb8t
X-Developer-Key: i=ftruncev@gmail.com; a=ed25519;
 pk=gOiF6ZDBg7UvEnd2gP8u7/MWbBAQrRWPdd7GOrA51t4=
X-Endpoint-Received: by B4 Relay for ftruncev@gmail.com/20270101 with auth_id=2089
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

calc_concur_shares() (the default calc_group_shares implementation)
calls tg_cpus(tg) -> cpuset_num_cpus() under rq->lock on every
enqueue, dequeue, and tick at every cgroup hierarchy level, even when
tg_tasks(tg) <= 1. cpuset_num_cpus() currently dereferences
cs->effective_cpus (an offstack allocation when
CONFIG_CPUMASK_OFFSTACK=y) and runs an O(NR_CPUS) lockless
cpumask_weight() scan that also races with cpumask_copy() under
callback_lock.

Patch 1 caches nr_effective_cpus in struct cpuset (updated via
WRITE_ONCE under callback_lock / __init at all 11 mutation sites in
cpuset.c and cpuset-v1.c) and reads it locklessly in O(1) via READ_ONCE.
Patch 2 skips tg_cpus(tg) in calc_concur_shares() when tg_tasks(tg) <= 1.

Compiled with W=1 (0 warnings) and boot-tested on Linux 7.4.0 x86_64 KVM
with CONFIG_CPUSETS=y, CONFIG_CPUSETS_V1=y, and CONFIG_PROVE_LOCKING=y.

Signed-off-by: Fedor Truntsev <ftruncev@gmail.com>
---
Fedor Truntsev (2):
      cgroup/cpuset: cache nr_effective_cpus in struct cpuset
      sched/fair: fast-path calc_concur_shares() for single-task groups

 kernel/cgroup/cpuset-internal.h |  6 ++++++
 kernel/cgroup/cpuset-v1.c       |  2 ++
 kernel/cgroup/cpuset.c          | 18 +++++++++++++-----
 kernel/sched/fair.c             | 13 +++++++++++--
 4 files changed, 32 insertions(+), 7 deletions(-)
---
base-commit: 4282ca8931bb8199f569bb2bb46752b22b6b31f4
change-id: 20270102-sched-cpuset-concur-shares-44a5ae133852

Best regards,
-- 
Fedor Truntsev <ftruncev@gmail.com>

