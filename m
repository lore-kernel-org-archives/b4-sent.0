From: Dickson Wu <dickson.wu@certik.com>
Date: Fri, 11 Dec 2026 22:15:46 +0000
Message-Id: <20261211-jammy-2026-43067-v1-0-32fa65b295c0@certik.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIABJ2HGsC/yWMQQ6DIBBFr2Jm3UkAicRepekCcFoxFRpGmxrj3
 YV2+V7+fzsw5UAM12aHTJ/AIcUC8tKAH218EoahMCihOqmkxMnO84YVUbeiMyh6pU3bO6GFgXJ
 7Z3qE7y95u/+ZVzeRX2qnLpxlQpdt9GNVTHFYUnph9XAcJ5sO7hqUAAAA
X-Change-ID: 20261211-jammy-2026-43067-0924739b0407
Subject: [SRU][Jammy][PATCH 0/1] CVE-2026-43067
To: kernel-team@lists.ubuntu.com
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797027346; l=938;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=HMDs4sVM9qwhB4hetYOHrbCdCNpOh5X5kGYFlhzj0jA=;
 b=w66dBjtngubQTSXzNvtRA8xjVEg6WV0tmX/5G41z6Dw2qeN43LeniEOajJGMR02dV5P11zaC8
 TXGEIU3ljaTCiQZyhXUS4c04uiet9iY+e+MJlTNGWnO0kQRnRQnEHFb
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

[Impact]
The ext4 allocator can start its group search beyond the allocation group
limit for an indirect-mapped file.

[Fix]
Apply the upstream wraparound guard to the inline group search in Jammy.

[Test Plan]
Both kernels built fs/ext4/mballoc.o with W=1 and matching diagnostics,
built bzImage and booted under KVM. Both passed ext4_inode_test. A
separate guest run mounted an ext4 filesystem without extents or
64-bit blocks, wrote and synced a file, remounted read-only and
verified the file. The high-group wraparound case was outside runtime
coverage.

[Where problems could occur]
Watch allocation near group boundaries, including free-space search and
group prefetch behavior.

---
Theodore Ts'o (1):
      ext4: handle wraparound when searching for blocks for indirect mapped blocks

 fs/ext4/mballoc.c | 2 ++
 1 file changed, 2 insertions(+)
---
base-commit: 29d6deffc4ca6f73143cae15da680259895be0d6
