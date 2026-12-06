From: Jakub Ludera <jakub_ludera@tuta.io>
Date: Sun, 06 Dec 2026 04:30:03 +0100
Subject: [PATCH v2 2/3] drm/nouveau/therm/gp100: wire up fan PWM callbacks
 on Pascal
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-fix-gp100-hwmon-pwm-v2-2-701cd99b3585@tuta.io>
References: <20261206-fix-gp100-hwmon-pwm-v2-0-701cd99b3585@tuta.io>
In-Reply-To: <20261206-fix-gp100-hwmon-pwm-v2-0-701cd99b3585@tuta.io>
To: Lyude Paul <lyude@redhat.com>, Danilo Krummrich <dakr@kernel.org>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: dri-devel@lists.freedesktop.org, nouveau@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, Jakub Ludera <jakub_ludera@tuta.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796527802; l=3390;
 i=jakub_ludera@tuta.io; s=20261205; h=from:subject:message-id;
 bh=0Dflt2mK9dw2qhUkIuvxQBoJLebirEp3fr92cMKSwkY=;
 b=Ev6u92KVKdkEl9ytcgD4qQbR+da7hRtF4tJu47ssQBDg3jZApe+0SRxKhYJ8kWZ89YbQERgXn
 cxQ0R5GV4qFBrjZtbr8t3mwiXdDLBctZzknUfJzHY43NCS4Q7PyXbGo
X-Developer-Key: i=jakub_ludera@tuta.io; a=ed25519;
 pk=PUqucmFLe292OYjR65M4jI5TnRJKljObf0+4MHb+N7c=
X-Endpoint-Received: by B4 Relay for jakub_ludera@tuta.io/20261205 with auth_id=1760
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

gp100_therm currently omits the PWM and fan tachometer callbacks,
causing nvkm_therm_fan_ctor() to fail creating a PWM fan instance and
fall back to nvkm_fantog_create() (which initializes fan->percent to
100).

Pascal uses the same 0x10eb10/0x10eb14/0x10eb20/0x10eb24 PWM register
interface as GM107. Export the gm107 PWM callbacks in priv.h and wire
them up in gp100_therm so hwmon can read the actual hardware fan PWM
duty cycle.

Signed-off-by: Jakub Ludera <jakub_ludera@tuta.io>
---
 drivers/gpu/drm/nouveau/nvkm/subdev/therm/gm107.c | 8 ++++----
 drivers/gpu/drm/nouveau/nvkm/subdev/therm/gp100.c | 4 ++++
 drivers/gpu/drm/nouveau/nvkm/subdev/therm/priv.h  | 5 +++++
 3 files changed, 13 insertions(+), 4 deletions(-)

diff --git a/drivers/gpu/drm/nouveau/nvkm/subdev/therm/gm107.c b/drivers/gpu/drm/nouveau/nvkm/subdev/therm/gm107.c
index c845fd392f58..080f88fe569d 100644
--- a/drivers/gpu/drm/nouveau/nvkm/subdev/therm/gm107.c
+++ b/drivers/gpu/drm/nouveau/nvkm/subdev/therm/gm107.c
@@ -23,14 +23,14 @@
  */
 #include "priv.h"
 
-static int
+int
 gm107_fan_pwm_ctrl(struct nvkm_therm *therm, int line, bool enable)
 {
 	/* nothing to do, it seems hardwired */
 	return 0;
 }
 
-static int
+int
 gm107_fan_pwm_get(struct nvkm_therm *therm, int line, u32 *divs, u32 *duty)
 {
 	struct nvkm_device *device = therm->subdev.device;
@@ -39,7 +39,7 @@ gm107_fan_pwm_get(struct nvkm_therm *therm, int line, u32 *divs, u32 *duty)
 	return 0;
 }
 
-static int
+int
 gm107_fan_pwm_set(struct nvkm_therm *therm, int line, u32 divs, u32 duty)
 {
 	struct nvkm_device *device = therm->subdev.device;
@@ -48,7 +48,7 @@ gm107_fan_pwm_set(struct nvkm_therm *therm, int line, u32 divs, u32 duty)
 	return 0;
 }
 
-static int
+int
 gm107_fan_pwm_clock(struct nvkm_therm *therm, int line)
 {
 	return therm->subdev.device->crystal * 1000;
diff --git a/drivers/gpu/drm/nouveau/nvkm/subdev/therm/gp100.c b/drivers/gpu/drm/nouveau/nvkm/subdev/therm/gp100.c
index 25de5889119e..0857be567d6d 100644
--- a/drivers/gpu/drm/nouveau/nvkm/subdev/therm/gp100.c
+++ b/drivers/gpu/drm/nouveau/nvkm/subdev/therm/gp100.c
@@ -46,6 +46,10 @@ gp100_temp_get(struct nvkm_therm *therm)
 
 static const struct nvkm_therm_func
 gp100_therm = {
+	.pwm_ctrl = gm107_fan_pwm_ctrl,
+	.pwm_get = gm107_fan_pwm_get,
+	.pwm_set = gm107_fan_pwm_set,
+	.pwm_clock = gm107_fan_pwm_clock,
 	.temp_get = gp100_temp_get,
 	.program_alarms = nvkm_therm_program_alarms_polling,
 };
diff --git a/drivers/gpu/drm/nouveau/nvkm/subdev/therm/priv.h b/drivers/gpu/drm/nouveau/nvkm/subdev/therm/priv.h
index 54e960589411..d573aa74f71b 100644
--- a/drivers/gpu/drm/nouveau/nvkm/subdev/therm/priv.h
+++ b/drivers/gpu/drm/nouveau/nvkm/subdev/therm/priv.h
@@ -131,6 +131,11 @@ void gk104_therm_init(struct nvkm_therm *);
 void gk104_clkgate_enable(struct nvkm_therm *);
 void gk104_clkgate_fini(struct nvkm_therm *, bool);
 
+int gm107_fan_pwm_ctrl(struct nvkm_therm *, int, bool);
+int gm107_fan_pwm_get(struct nvkm_therm *, int, u32 *, u32 *);
+int gm107_fan_pwm_set(struct nvkm_therm *, int, u32, u32);
+int gm107_fan_pwm_clock(struct nvkm_therm *, int);
+
 int nvkm_fanpwm_create(struct nvkm_therm *, struct dcb_gpio_func *);
 int nvkm_fantog_create(struct nvkm_therm *, struct dcb_gpio_func *);
 int nvkm_fannil_create(struct nvkm_therm *);

-- 
2.56.1

