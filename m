From: Jakub Ludera <jakub_ludera@tuta.io>
Date: Sun, 06 Dec 2026 04:30:04 +0100
Subject: [PATCH v2 3/3] drm/nouveau/hwmon: hide pwm1_enable and make pwm1
 read-only when PMU controls fan
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-fix-gp100-hwmon-pwm-v2-3-701cd99b3585@tuta.io>
References: <20261206-fix-gp100-hwmon-pwm-v2-0-701cd99b3585@tuta.io>
In-Reply-To: <20261206-fix-gp100-hwmon-pwm-v2-0-701cd99b3585@tuta.io>
To: Lyude Paul <lyude@redhat.com>, Danilo Krummrich <dakr@kernel.org>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: dri-devel@lists.freedesktop.org, nouveau@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, Jakub Ludera <jakub_ludera@tuta.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796527802; l=2590;
 i=jakub_ludera@tuta.io; s=20261205; h=from:subject:message-id;
 bh=stK9i2961opbZ+T0u8LFR7oMhGaCpmBFzzqjIrd1+gc=;
 b=Q2D1IydpGMp8dIEz7PiT7ZZ8WsI/sJDlrTXksXA1t9TE3Pe6wW1/vYNCopD7AecNH5iTa78BN
 Ny6c0fsCPMgDbiDMHXLNL9UUlsA1ygjyqKPXoBG+7Qo72GBMGi5XJ9A
X-Developer-Key: i=jakub_ludera@tuta.io; a=ed25519;
 pk=PUqucmFLe292OYjR65M4jI5TnRJKljObf0+4MHb+N7c=
X-Endpoint-Received: by B4 Relay for jakub_ludera@tuta.io/20261205 with auth_id=1760
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When fan management is controlled by the GPU's VBIOS/PREOS PMU
firmware, nvkm_pmu_fan_controlled() returns true and
nvkm_therm_fan_mode() rejects software transitions to manual or
automatic fan control with -EINVAL.

Fall back to NVKM_THERM_CTRL_NONE (0) in nvkm_therm_oneinit() when
NVKM_THERM_CTRL_AUTO fails so therm->mode does not remain at its
uninitialized -1 value, and check nvkm_pmu_fan_controlled() in
nouveau_pwm_is_visible() to hide pwm1_enable and expose pwm1 as
read-only (0444) on PMU-controlled GPUs while preserving manual fan
control on legacy GPUs without an internal thermal sensor.

Signed-off-by: Jakub Ludera <jakub_ludera@tuta.io>
---
 drivers/gpu/drm/nouveau/nouveau_hwmon.c          | 7 ++++++-
 drivers/gpu/drm/nouveau/nvkm/subdev/therm/base.c | 3 ++-
 2 files changed, 8 insertions(+), 2 deletions(-)

diff --git a/drivers/gpu/drm/nouveau/nouveau_hwmon.c b/drivers/gpu/drm/nouveau/nouveau_hwmon.c
index 726397ab035d..549b3c3d80b0 100644
--- a/drivers/gpu/drm/nouveau/nouveau_hwmon.c
+++ b/drivers/gpu/drm/nouveau/nouveau_hwmon.c
@@ -33,6 +33,7 @@
 #include "nouveau_hwmon.h"
 
 #include <nvkm/subdev/iccsense.h>
+#include <nvkm/subdev/pmu.h>
 #include <nvkm/subdev/volt.h>
 
 #if defined(CONFIG_HWMON) || (defined(MODULE) && defined(CONFIG_HWMON_MODULE))
@@ -297,15 +298,19 @@ nouveau_pwm_is_visible(const void *data, u32 attr, int channel)
 {
 	struct nouveau_drm *drm = nouveau_drm((struct drm_device *)data);
 	struct nvkm_therm *therm = nvxx_therm(drm);
+	bool pmu_fan;
 
 	if (!therm || !therm->attr_get || !therm->fan_get ||
 	    therm->fan_get(therm) < 0)
 		return 0;
 
+	pmu_fan = nvkm_pmu_fan_controlled(therm->subdev.device);
+
 	switch (attr) {
 	case hwmon_pwm_enable:
+		return pmu_fan ? 0 : 0644;
 	case hwmon_pwm_input:
-		return 0644;
+		return pmu_fan ? 0444 : 0644;
 	default:
 		return 0;
 	}
diff --git a/drivers/gpu/drm/nouveau/nvkm/subdev/therm/base.c b/drivers/gpu/drm/nouveau/nvkm/subdev/therm/base.c
index 224222914f1c..6b3fd1644665 100644
--- a/drivers/gpu/drm/nouveau/nvkm/subdev/therm/base.c
+++ b/drivers/gpu/drm/nouveau/nvkm/subdev/therm/base.c
@@ -366,7 +366,8 @@ nvkm_therm_oneinit(struct nvkm_subdev *subdev)
 	nvkm_therm_sensor_ctor(therm);
 	nvkm_therm_ic_ctor(therm);
 	nvkm_therm_fan_ctor(therm);
-	nvkm_therm_fan_mode(therm, NVKM_THERM_CTRL_AUTO);
+	if (nvkm_therm_fan_mode(therm, NVKM_THERM_CTRL_AUTO))
+		nvkm_therm_fan_mode(therm, NVKM_THERM_CTRL_NONE);
 	nvkm_therm_sensor_preinit(therm);
 	nvkm_therm_clkgate_oneinit(therm);
 	return 0;

-- 
2.56.1

