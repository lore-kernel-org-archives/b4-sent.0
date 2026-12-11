From: Dickson Wu <dickson.wu@certik.com>
Subject: [PATCH 6.12.y 0/3] fbdev mode sysfs fixes for 6.12.y
Date: Fri, 11 Dec 2026 06:49:03 +0000
Message-Id: <20261211-fbdev-612-v1-0-b2142570a17f@certik.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAN+cG2sC/z2NwQrCMBBEf6Xs2a1N1BT8leIhyW5tRBLJ1qKU/
 ruJgreZx2NmBeEcWODcrJB5CRJSLEXtGvCTjVfGQKWD7rRRWikcHfGCJaPp9ZFP1B/Id1D8R+Y
 xvL5bA5hW6fYNlx+Xp7uxn+tQNZ0VRpdt9FNFwpHmlO5Y+f5/ANv2AbPAPhGfAAAA
X-Change-ID: 20261211-fbdev-612-6724e5d73dc0
To: stable@vger.kernel.org
Cc: Helge Deller <deller@gmx.de>, Melbin K Mathew <mlbnkm1@gmail.com>, 
 linux-fbdev@vger.kernel.org, dri-devel@lists.freedesktop.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796971743; l=1254;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=7FagwaAw3ADLBw4gNhOjN/4fAg1r2Fe0B6YMdXrEHSs=;
 b=8/9lNwYLleXaqfjoleT9RddTAKrE1mvvdDh+3cgUHJqPs4RlvzsgbsN49NhuYYWAMgOW+gKiX
 EUKFoBeg5b3ACsnRaEq8wrF5lhGkbIgcke7vB58hI33KCP75t6d6fHw
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Three fbdev fixes for CVE-2026-80580 and CVE-2026-80579, in upstream
order. Upstream tagged them for v7.1+, but 6.18.y already carries all
three (0991aaea7fe5, 383c62676dde, 1e907f2cfa87) and the same mode
sysfs code is in 6.12.y.

1. fbdev: bound mode sysfs output to the sysfs buffer (clean pick)
2. fbdev: clear fb_info->mode before deleting a videomode (clean pick)
3. fbdev: serialize mode sysfs access with lock_fb_info(), context
   adapted for 6.12.y's FB_SYSFS_FLAG_ATTR.

Tested on v6.12.121, details in each patch.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.

---
Melbin K Mathew (3):
      fbdev: bound mode sysfs output to the sysfs buffer
      fbdev: clear fb_info->mode before deleting a videomode
      fbdev: serialize mode sysfs access with lock_fb_info()

 drivers/video/fbdev/core/fbmem.c   |  5 +++-
 drivers/video/fbdev/core/fbsysfs.c | 59 ++++++++++++++++++++++++++++++--------
 2 files changed, 51 insertions(+), 13 deletions(-)
---
base-commit: 9d1a0a88d90ae4f45ec1a123b0a20ffd35ae54e4
change-id: 20261211-fbdev-612-6724e5d73dc0

Best regards,
--  
Dickson Wu <dickson.wu@certik.com>

