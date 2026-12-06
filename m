From: Jakub Ludera <jakub_ludera@tuta.io>
Date: Sun, 06 Dec 2026 04:30:02 +0100
Subject: [PATCH v2 1/3] drm/nouveau/therm: guard fanboost against PMU
 control and split gv100_therm
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-fix-gp100-hwmon-pwm-v2-1-701cd99b3585@tuta.io>
References: <20261206-fix-gp100-hwmon-pwm-v2-0-701cd99b3585@tuta.io>
In-Reply-To: <20261206-fix-gp100-hwmon-pwm-v2-0-701cd99b3585@tuta.io>
To: Lyude Paul <lyude@redhat.com>, Danilo Krummrich <dakr@kernel.org>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: dri-devel@lists.freedesktop.org, nouveau@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, Jakub Ludera <jakub_ludera@tuta.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796527802; l=6249;
 i=jakub_ludera@tuta.io; s=20261205; h=from:subject:message-id;
 bh=OFh03Gt4kav4ekkvXBtzDTgaZ78XHu/en3qiim+QzI0=;
 b=eb8+H+h38MVC5JBoUWKZXHVJrxwTiTYVMAUUQNRWvdLdv7DSkYqy/bH7H0g0EyVTyPaSVu4Ze
 bpThg3X3BZuANKNJT+Rp+h50gouxJHGOSJx1waTRGRJpjsJRMcPG4oj
X-Developer-Key: i=jakub_ludera@tuta.io; a=ed25519;
 pk=PUqucmFLe292OYjR65M4jI5TnRJKljObf0+4MHb+N7c=
X-Endpoint-Received: by B4 Relay for jakub_ludera@tuta.io/20261205 with auth_id=1760
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When fan management is controlled by VBIOS/PREOS PMU firmware,
NVKM_THERM_THRS_FANBOOST should not invoke nvkm_therm_fan_set(), which
would issue unsynchronized PWM MMIO writes and potentially zero the
fan duty cycle when VBIOS fan tables are unparsed. Skip fanboost
fan updates when nvkm_pmu_fan_controlled() is true.

Also split out gv100_therm_new() for Volta (GV100) and Turing
(TU102-TU117) so subsequent Pascal PWM register wiring in gp100_therm
does not apply 0x10eb10-0x10eb24 offsets to Volta+ chipsets where the
PGC6_SCI block moved to 0x118f00.

Signed-off-by: Jakub Ludera <jakub_ludera@tuta.io>
---
 drivers/gpu/drm/nouveau/include/nvkm/subdev/therm.h |  1 +
 drivers/gpu/drm/nouveau/nvkm/engine/device/base.c   | 12 ++++++------
 drivers/gpu/drm/nouveau/nvkm/subdev/therm/gp100.c   | 16 ++++++++++++++++
 drivers/gpu/drm/nouveau/nvkm/subdev/therm/temp.c    |  4 +++-
 4 files changed, 26 insertions(+), 7 deletions(-)

diff --git a/drivers/gpu/drm/nouveau/include/nvkm/subdev/therm.h b/drivers/gpu/drm/nouveau/include/nvkm/subdev/therm.h
index bd04f49272a6..eb416f36f60a 100644
--- a/drivers/gpu/drm/nouveau/include/nvkm/subdev/therm.h
+++ b/drivers/gpu/drm/nouveau/include/nvkm/subdev/therm.h
@@ -116,4 +116,5 @@ int gk104_therm_new(struct nvkm_device *, enum nvkm_subdev_type, int inst, struc
 int gm107_therm_new(struct nvkm_device *, enum nvkm_subdev_type, int inst, struct nvkm_therm **);
 int gm200_therm_new(struct nvkm_device *, enum nvkm_subdev_type, int inst, struct nvkm_therm **);
 int gp100_therm_new(struct nvkm_device *, enum nvkm_subdev_type, int inst, struct nvkm_therm **);
+int gv100_therm_new(struct nvkm_device *, enum nvkm_subdev_type, int inst, struct nvkm_therm **);
 #endif
diff --git a/drivers/gpu/drm/nouveau/nvkm/engine/device/base.c b/drivers/gpu/drm/nouveau/nvkm/engine/device/base.c
index a2ed8c4fe52a..bf8efb15f324 100644
--- a/drivers/gpu/drm/nouveau/nvkm/engine/device/base.c
+++ b/drivers/gpu/drm/nouveau/nvkm/engine/device/base.c
@@ -2320,7 +2320,7 @@ nv140_chipset = {
 	.pci      = { 0x00000001, gp100_pci_new },
 	.pmu      = { 0x00000001, gp102_pmu_new },
 	.privring = { 0x00000001, gm200_privring_new },
-	.therm    = { 0x00000001, gp100_therm_new },
+	.therm    = { 0x00000001, gv100_therm_new },
 	.timer    = { 0x00000001, gk20a_timer_new },
 	.top      = { 0x00000001, gk104_top_new },
 	.vfn      = { 0x00000001, gv100_vfn_new },
@@ -2355,7 +2355,7 @@ nv162_chipset = {
 	.pci      = { 0x00000001, gp100_pci_new },
 	.pmu      = { 0x00000001, gp102_pmu_new },
 	.privring = { 0x00000001, gm200_privring_new },
-	.therm    = { 0x00000001, gp100_therm_new },
+	.therm    = { 0x00000001, gv100_therm_new },
 	.timer    = { 0x00000001, gk20a_timer_new },
 	.top      = { 0x00000001, gk104_top_new },
 	.vfn      = { 0x00000001, tu102_vfn_new },
@@ -2390,7 +2390,7 @@ nv164_chipset = {
 	.pci      = { 0x00000001, gp100_pci_new },
 	.pmu      = { 0x00000001, gp102_pmu_new },
 	.privring = { 0x00000001, gm200_privring_new },
-	.therm    = { 0x00000001, gp100_therm_new },
+	.therm    = { 0x00000001, gv100_therm_new },
 	.timer    = { 0x00000001, gk20a_timer_new },
 	.top      = { 0x00000001, gk104_top_new },
 	.vfn      = { 0x00000001, tu102_vfn_new },
@@ -2425,7 +2425,7 @@ nv166_chipset = {
 	.pci      = { 0x00000001, gp100_pci_new },
 	.pmu      = { 0x00000001, gp102_pmu_new },
 	.privring = { 0x00000001, gm200_privring_new },
-	.therm    = { 0x00000001, gp100_therm_new },
+	.therm    = { 0x00000001, gv100_therm_new },
 	.timer    = { 0x00000001, gk20a_timer_new },
 	.top      = { 0x00000001, gk104_top_new },
 	.vfn      = { 0x00000001, tu102_vfn_new },
@@ -2460,7 +2460,7 @@ nv167_chipset = {
 	.pci      = { 0x00000001, gp100_pci_new },
 	.pmu      = { 0x00000001, gp102_pmu_new },
 	.privring = { 0x00000001, gm200_privring_new },
-	.therm    = { 0x00000001, gp100_therm_new },
+	.therm    = { 0x00000001, gv100_therm_new },
 	.timer    = { 0x00000001, gk20a_timer_new },
 	.top      = { 0x00000001, gk104_top_new },
 	.vfn      = { 0x00000001, tu102_vfn_new },
@@ -2495,7 +2495,7 @@ nv168_chipset = {
 	.pci      = { 0x00000001, gp100_pci_new },
 	.pmu      = { 0x00000001, gp102_pmu_new },
 	.privring = { 0x00000001, gm200_privring_new },
-	.therm    = { 0x00000001, gp100_therm_new },
+	.therm    = { 0x00000001, gv100_therm_new },
 	.timer    = { 0x00000001, gk20a_timer_new },
 	.top      = { 0x00000001, gk104_top_new },
 	.vfn      = { 0x00000001, tu102_vfn_new },
diff --git a/drivers/gpu/drm/nouveau/nvkm/subdev/therm/gp100.c b/drivers/gpu/drm/nouveau/nvkm/subdev/therm/gp100.c
index 5392833d3614..25de5889119e 100644
--- a/drivers/gpu/drm/nouveau/nvkm/subdev/therm/gp100.c
+++ b/drivers/gpu/drm/nouveau/nvkm/subdev/therm/gp100.c
@@ -50,6 +50,22 @@ gp100_therm = {
 	.program_alarms = nvkm_therm_program_alarms_polling,
 };
 
+static const struct nvkm_therm_func
+gv100_therm = {
+	.temp_get = gp100_temp_get,
+	.program_alarms = nvkm_therm_program_alarms_polling,
+};
+
+int
+gv100_therm_new(struct nvkm_device *device, enum nvkm_subdev_type type, int inst,
+		struct nvkm_therm **ptherm)
+{
+	if (nvkm_gsp_rm(device->gsp))
+		return -ENODEV;
+
+	return nvkm_therm_new_(&gv100_therm, device, type, inst, ptherm);
+}
+
 int
 gp100_therm_new(struct nvkm_device *device, enum nvkm_subdev_type type, int inst,
 		struct nvkm_therm **ptherm)
diff --git a/drivers/gpu/drm/nouveau/nvkm/subdev/therm/temp.c b/drivers/gpu/drm/nouveau/nvkm/subdev/therm/temp.c
index b828dec2e3e7..f1017f8b966e 100644
--- a/drivers/gpu/drm/nouveau/nvkm/subdev/therm/temp.c
+++ b/drivers/gpu/drm/nouveau/nvkm/subdev/therm/temp.c
@@ -23,6 +23,8 @@
  */
 #include "priv.h"
 
+#include <subdev/pmu.h>
+
 static void
 nvkm_therm_temp_set_defaults(struct nvkm_therm *therm)
 {
@@ -102,7 +104,7 @@ nvkm_therm_sensor_event(struct nvkm_therm *therm, enum nvkm_therm_thrs thrs,
 	active = (dir == NVKM_THERM_THRS_RISING);
 	switch (thrs) {
 	case NVKM_THERM_THRS_FANBOOST:
-		if (active) {
+		if (active && !nvkm_pmu_fan_controlled(subdev->device)) {
 			nvkm_therm_fan_set(therm, true, 100);
 			nvkm_therm_fan_mode(therm, NVKM_THERM_CTRL_AUTO);
 		}

-- 
2.56.1

