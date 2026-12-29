From: zengwenzheng <zengwenzheng@ncti-gba.cn>
Date: Wed, 30 Dec 2026 00:17:16 +0800
Subject: [PATCH] drm/amdgpu: Accept the BACO reset method at device
 initialization
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-baco-v1-1-9ba232608c89@ncti-gba.cn>
X-B4-Tracking: v=1; b=H4sIAAvdM2sC/yWMywqDMBBFf0VmbSCPVsRfERcz6bROwSgZWwriv
 zdpl+dyzj1AOQsrDM0Bmd+isqYCrm0gzpgebORWGLz1nfPBGsK4GuqvF+wc22B7KOqW+S6f380
 4/Vlf9OS417YahMqGMqY412lBSXCeX1soaDh/AAAA
X-Change-ID: 20261230-baco-b854a61e0308
To: amd-gfx@lists.freedesktop.org
Cc: dri-devel@lists.freedesktop.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798561046; l=3491;
 i=zengwenzheng@ncti-gba.cn; s=nctigba01; h=from:subject:message-id;
 bh=yw/YNcVGYssjw4h7xIbLY2aJF0vFSWgkE+hQLFzjAbs=;
 b=cS0wZcSycHDOS1XlL7bYQlLWLQnpdCeu+S+7N8Lg6erVfnkXKUTF0E+o0paKnWenDIJuvY7Dw
 bChbMkJWza2Ad3c0Gvgudj6tWcdrK5icgqpLm+ByN/COoyaELg0wG/R
X-Developer-Key: i=zengwenzheng@ncti-gba.cn; a=ed25519;
 pk=mzZOBwIIcXrlIx91GE+d+0VlVsFSE6X9j6CF09cRh+8=
X-Endpoint-Received: by B4 Relay for zengwenzheng@ncti-gba.cn/nctigba01 with auth_id=2044
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Adding AMD_RESET_METHOD_LINK before AMD_RESET_METHOD_BACO moved BACO
from 4 to 5. The module parameter description still advertises 4,
and amdgpu_device_check_arguments() resets 5 to the default before
the ASIC-specific code can select BACO.

ExtraQube reports that this prevents selecting BACO at boot for an
RX 6700 XT passed through to a VM, where the default mode1 reset
fails.

Use the enum constants for the validation bounds and fallback, and
update the parameter documentation to match the BACO value. Keep
the existing handling of 4 without advertising link reset as a user
override. The ASIC reset hooks do not select it from reset_method.

Developed with assistance from OpenAI Codex.

Fixes: 8ba904f54148 ("drm/amdgpu: Multi-GPU DPC recovery support")
Reported-by: ExtraQube <contact@extraqube.com>
Closes: https://lore.kernel.org/r/010601a27a3e8a1d-fe06305b-82fb-4091-8586-067891a3cc2b-000000@ap-northeast-1.amazonses.com/
Signed-off-by: zengwenzheng <zengwenzheng@ncti-gba.cn>
---
Resending to the lists only after a temporary delivery failure.

I built the affected objects on x86_64 and tested the argument check
and Navi selection logic in isolation. I did not test a physical GPU reset.

ExtraQube, could you test this with amdgpu.reset_method=5 at boot
in your passthrough VM and confirm whether BACO recovery works
without the sysfs workaround?
---
 drivers/gpu/drm/amd/amdgpu/amdgpu_device.c | 5 +++--
 drivers/gpu/drm/amd/amdgpu/amdgpu_drv.c    | 6 ++++--
 2 files changed, 7 insertions(+), 4 deletions(-)

diff --git a/drivers/gpu/drm/amd/amdgpu/amdgpu_device.c b/drivers/gpu/drm/amd/amdgpu/amdgpu_device.c
index f6a1c1ed61f0..c937b8ea6ccc 100644
--- a/drivers/gpu/drm/amd/amdgpu/amdgpu_device.c
+++ b/drivers/gpu/drm/amd/amdgpu/amdgpu_device.c
@@ -1620,9 +1620,10 @@ static int amdgpu_device_check_arguments(struct amdgpu_device *adev)
 		amdgpu_sched_hw_submission = roundup_pow_of_two(amdgpu_sched_hw_submission);
 	}
 
-	if (amdgpu_reset_method < -1 || amdgpu_reset_method > 4) {
+	if (amdgpu_reset_method < AMD_RESET_METHOD_NONE ||
+	    amdgpu_reset_method > AMD_RESET_METHOD_BACO) {
 		dev_warn(adev->dev, "invalid option for reset method, reverting to default\n");
-		amdgpu_reset_method = -1;
+		amdgpu_reset_method = AMD_RESET_METHOD_NONE;
 	}
 
 	amdgpu_device_check_smu_prv_buffer_size(adev);
diff --git a/drivers/gpu/drm/amd/amdgpu/amdgpu_drv.c b/drivers/gpu/drm/amd/amdgpu/amdgpu_drv.c
index d671471fb698..fb373178866d 100644
--- a/drivers/gpu/drm/amd/amdgpu/amdgpu_drv.c
+++ b/drivers/gpu/drm/amd/amdgpu/amdgpu_drv.c
@@ -959,9 +959,11 @@ module_param_named(freesync_video, amdgpu_freesync_vid_mode, uint, 0444);
 
 /**
  * DOC: reset_method (int)
- * GPU reset method (-1 = auto (default), 0 = legacy, 1 = mode0, 2 = mode1, 3 = mode2, 4 = baco)
+ * GPU reset method (-1 = auto (default), 0 = legacy, 1 = mode0,
+ * 2 = mode1, 3 = mode2, 5 = baco/bamaco).
  */
-MODULE_PARM_DESC(reset_method, "GPU reset method (-1 = auto (default), 0 = legacy, 1 = mode0, 2 = mode1, 3 = mode2, 4 = baco/bamaco)");
+MODULE_PARM_DESC(reset_method,
+		 "GPU reset method (-1 = auto (default), 0 = legacy, 1 = mode0, 2 = mode1, 3 = mode2, 5 = baco/bamaco)");
 module_param_named_unsafe(reset_method, amdgpu_reset_method, int, 0644);
 
 /**

---
base-commit: ec4bfec84a86f7dc056c3d44d7bf27e394e2c2d7
change-id: 20261230-baco-b854a61e0308

Best regards,
--  
zengwenzheng <zengwenzheng@ncti-gba.cn>

