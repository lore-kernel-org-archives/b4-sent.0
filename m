From: Devon Openheim <devopenm@proton.me>
Date: Mon, 14 Dec 2026 12:15:50 +0100
Subject: [PATCH] drm/msm/adreno: skip duplicate debugfs_init on unified
 debugfs root
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-b4-adreno-debugfs-dup-v1-1-0884deeac6b1@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMQQ7CIBBFr9LM2jEWSQlexbhgYNrigjZMaUya3
 l3Q5Xv5/x0gnCMLPLoDMu9R4pIq9JcO/OzSxBhDZVA3NfSq10gaXcicFgxMZRoFQ1nRKKvu1g+
 GLEH9rpnH+Pl1n68/S6E3+63F2oKcMFJ2yc9N7eaqMXuDzcN5fgE+94shmQAAAA==
X-Change-ID: 20261214-b4-adreno-debugfs-dup-729239c67b9b
To: Rob Clark <robin.clark@oss.qualcomm.com>, Sean Paul <sean@poorly.run>, 
 Konrad Dybcio <konradybcio@kernel.org>, 
 Akhil P Oommen <akhilpo@oss.qualcomm.com>, 
 Dmitry Baryshkov <lumag@kernel.org>, 
 Abhinav Kumar <abhinav.kumar@linux.dev>, 
 Jessica Zhang <jesszhan0024@gmail.com>, 
 Marijn Suijten <marijn.suijten@somainline.org>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: linux-arm-msm@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 freedreno@lists.freedesktop.org, Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797246949; l=1733;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=bQQ7UOqL2Ht2DqnQkUtA65JcXeWoJ5VWPck7WOfpW9Q=;
 b=lgNdhTyIhesP8HRs/jRzmGgLysbkjpQy/HTcOVniDJohh2T9N72zlKYVzcliQEHDnhOKXlw/p
 9PyUEOYswHuDtmQ9mEsJb8xuY2tVTJiisfDOC5oi3c5EW27AsnBpEIH
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since DRM unified minor->debugfs_root to point to dev->debugfs_root,
dev->primary->debugfs_root and dev->render->debugfs_root reference the
same dentry.

Calling gpu->funcs->debugfs_init() unconditionally for both
dev->primary and dev->render causes duplicate debugfs file creation
warnings (e.g. pfp, me, meq, roq, reset) during probe on Adreno GPUs.

Skip the dev->render debugfs_init() call when dev->render is NULL or
shares the same debugfs_root as dev->primary.

Signed-off-by: Devon Openheim <devopenm@proton.me>
---
 drivers/gpu/drm/msm/adreno/adreno_device.c | 9 +++++++--
 1 file changed, 7 insertions(+), 2 deletions(-)

diff --git a/drivers/gpu/drm/msm/adreno/adreno_device.c b/drivers/gpu/drm/msm/adreno/adreno_device.c
index 7108d4aa5..d3677aad6 100644
--- a/drivers/gpu/drm/msm/adreno/adreno_device.c
+++ b/drivers/gpu/drm/msm/adreno/adreno_device.c
@@ -6,6 +6,8 @@
  * Copyright (c) 2014,2017 The Linux Foundation. All rights reserved.
  */
 
+#include <drm/drm_file.h>
+
 #include "adreno_gpu.h"
 
 bool hang_debug = false;
@@ -124,8 +126,11 @@ struct msm_gpu *adreno_load_gpu(struct drm_device *dev)
 
 #ifdef CONFIG_DEBUG_FS
 	if (gpu->funcs->debugfs_init) {
-		gpu->funcs->debugfs_init(gpu, dev->primary);
-		gpu->funcs->debugfs_init(gpu, dev->render);
+		if (dev->primary)
+			gpu->funcs->debugfs_init(gpu, dev->primary);
+		if (dev->render && (!dev->primary ||
+				    dev->render->debugfs_root != dev->primary->debugfs_root))
+			gpu->funcs->debugfs_init(gpu, dev->render);
 	}
 #endif
 

---
base-commit: c7e6e95444f8ce006354c276220cbcf1948d086a
change-id: 20261214-b4-adreno-debugfs-dup-729239c67b9b

Best regards,
--  
Devon Openheim <devopenm@proton.me>

