From: Suyuan Wang <shyckless@gmail.com>
Date: Sat, 19 Dec 2026 12:29:21 +0000
Subject: [PATCH v2] accel/amdxdna: Require CAP_SYS_NICE for real-time
 hardware contexts
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-amdxdna-rt-prio-v2-1-c103eb40603e@gmail.com>
X-B4-Tracking: v=1; b=H4sIAKB4JmsC/yXMQQ5AMBBA0avIrE2ijQiuIhalU0aiZIpIxN0Vy
 7f4/4JAwhSgTi4QOjjw4iN0mkA/Gj8Qso0GnelCaVWhme1pvUHZcBVesCpz6owj5QoLsVqFHJ/
 fsWl/h72bqN/eDdz3A7QVVEBzAAAA
X-Change-ID: 20261219-amdxdna-rt-prio-984ebafe1f6d
To: ogabbay@kernel.org, lizhi.hou@amd.com, mamin506@gmail.com
Cc: dri-devel@lists.freedesktop.org, superm1@kernel.org, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797683361; l=2878;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=zEmWcJml2aca/qlhMVbEjoK300IXzvijmlEu+Kmhn3o=;
 b=Ub5Er7VScsUxVoKJ642PKqaCdXzcDlL9Nr5yELGPzbWFAKNM0Hz7eIaNfOlbPdhHk+AWT6WVs
 AZPij3pxRNxCfhqM+ei0NQhlBIBFYDIy+ghuBCOD5AHM2fLOpfewfXl
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

amdxdna_drm_create_hwctx_ioctl() copies the QoS settings, including the
priority, from the caller and uses them as they are:

	if (copy_from_user(&hwctx->qos, u64_to_user_ptr(args->qos_p),
			   sizeof(hwctx->qos))) {

On AIE2 firmware with the AIE2_PREEMPT feature, the priority mapping
introduced by commit 332070795bd9 ("accel/amdxdna: Enable hardware
context priority") translates AMDXDNA_QOS_REALTIME_PRIORITY to
PRIORITY_REALTIME. AIE4 maps the same request to
AIE4_CONTEXT_PRIORITY_BAND_REAL_TIME.

Neither path requires an additional privilege check, so an
unprivileged caller with access to the accel node can request the
firmware's real-time scheduling class.

GPU drivers keep elevated scheduling priorities for privileged users,
for example commit 5f7762042f8a ("drm/panthor: Restrict high
priorities on group_create") requires CAP_SYS_NICE or DRM master. An
accel node has no DRM master, so require CAP_SYS_NICE for real-time
contexts and return -EPERM otherwise. AMDXDNA_QOS_HIGH_PRIORITY is
what AIE2 uses when no priority is given, so it is left alone.

Found with a static analysis tool and checked by hand.

Fixes: 332070795bd9 ("accel/amdxdna: Enable hardware context priority")
Reviewed-by: Lizhi Hou <lizhi.hou@amd.com>
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
Changes in v2:
- Not an RFC any more. No code change.
- Add Lizhi's Reviewed-by.

The check applies to the requested priority on all devices, so explicit
REALTIME requests on AIE2 firmware without AIE2_PREEMPT, which used to
fall back to HIGH, now need CAP_SYS_NICE as well. Compile tested only
(W=1, sparse), not tested on hardware.

v1: https://lore.kernel.org/dri-devel/20261209-amdxdna-rt-prio-v1-1-0771c08130a3@gmail.com/
---
 drivers/accel/amdxdna/amdxdna_ctx.c | 9 +++++++++
 1 file changed, 9 insertions(+)

diff --git a/drivers/accel/amdxdna/amdxdna_ctx.c b/drivers/accel/amdxdna/amdxdna_ctx.c
index 341392139bab..97ef6f2a4f32 100644
--- a/drivers/accel/amdxdna/amdxdna_ctx.c
+++ b/drivers/accel/amdxdna/amdxdna_ctx.c
@@ -11,6 +11,7 @@
 #include <drm/drm_gem_shmem_helper.h>
 #include <drm/drm_print.h>
 #include <drm/gpu_scheduler.h>
+#include <linux/capability.h>
 #include <linux/xarray.h>
 #include <trace/events/amdxdna.h>
 
@@ -246,6 +247,14 @@ int amdxdna_drm_create_hwctx_ioctl(struct drm_device *dev, void *data, struct dr
 		return -EFAULT;
 	}
 
+	/* Reserve real-time priority for privileged callers */
+	if (hwctx->qos.priority == AMDXDNA_QOS_REALTIME_PRIORITY &&
+	    !capable(CAP_SYS_NICE)) {
+		XDNA_DBG(xdna, "Real-time priority needs CAP_SYS_NICE");
+		kfree(hwctx);
+		return -EPERM;
+	}
+
 	hwctx->client = client;
 	hwctx->fw_ctx_id = -1;
 	hwctx->num_tiles = args->num_tiles;



