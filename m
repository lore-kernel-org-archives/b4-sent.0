From: Dickson Wu <dickson.wu@certik.com>
Subject: [PATCH 6.18.y 0/3] Three cgroup/cpuset fixes for 6.18.y
Date: Sat, 12 Dec 2026 01:14:36 +0000
Message-Id: <20261212-cpuset-618-v1-0-0e68ba381677@certik.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAPyfHGsC/0WNzQ7CIBCEX6XZs1sFLTZ9FeOBn63FGGhYajRN3
 13Qg8f5MvPNCkzJE8PQrJDo6dnHUILYNWAnHW6E3pUM8iCVkEKinRemjEr0KNy560Z9UvKooQz
 mRKN/fWUXUK3o2zdcf5wXcyebq6k2jWZCk3SwU0VMweUYH1j5/v8A2/YB4G1hFqEAAAA=
X-Change-ID: 20261212-cpuset-618-1d755fa4623a
To: stable@vger.kernel.org
Cc: Waiman Long <longman@redhat.com>, Tejun Heo <tj@kernel.org>, 
 Johannes Weiner <hannes@cmpxchg.org>, mkoutny@suse.com, 
 cgroups@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797038076; l=1758;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=SLuvM9Exo8Pi97no4hjrUUCW4jIbMQFUHzjuuJLfbF4=;
 b=0McjVimbi3CsgzikTDoFfWj8ONXzJnBnlvHCB3VE/t05UmTIz0RkaW6xi2DRRrzaVLpc2Wjh7
 Z/x9dkjTY6BANh9MobrtUQ+wiN6heqf2ANp1jyyqaS3nW/rX/3sIUAH
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

These backport three upstream cpuset fixes (CVE-2026-139194,
CVE-2026-139192 and CVE-2026-98972). The first two are applied in
upstream order; the third caches the cpuset_v2_mode mount option at
bind time instead of reading cpuset_cgrp_subsys.root later.

Tested on v6.18.67: x86_64 allmodconfig W=1 build of
kernel/cgroup/cpuset.o, base vs patched, no new warnings. Both kernels
boot under QEMU/KVM. The selftest rows added by patches 1 and 2 fail
on the base kernel and pass with the series; test_cpuset_prs.sh
otherwise stops at the same matrix row on base and patched. A cpuset
v1 mount with cpuset_v2_mode and a later cgroup2 mount behave the
same on both kernels.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.

---
Waiman Long (3):
      cgroup/cpuset: Don't allow a child root partition under an isolated parent
      cgroup/cpuset: Fix incorrect effective_cpus bug in update_cpumasks_hier()
      cgroup/cpuset: Don't access cpuset_cgrp_subsys.root in is_in_v2_mode()

 Documentation/admin-guide/cgroup-v2.rst           |  4 +-
 kernel/cgroup/cpuset-internal.h                   |  1 +
 kernel/cgroup/cpuset.c                            | 45 +++++++++++++++++++++--
 tools/testing/selftests/cgroup/test_cpuset_prs.sh | 25 ++++++++-----
 4 files changed, 61 insertions(+), 14 deletions(-)
---
base-commit: 18432203ad73e7a43af5a25973d8c8f0746a8121
change-id: 20261212-cpuset-618-1d755fa4623a

Best regards,
--  
Dickson Wu <dickson.wu@certik.com>

