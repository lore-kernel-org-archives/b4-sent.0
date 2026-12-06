From: Jakub Ludera <jakub_ludera@tuta.io>
Date: Sun, 06 Dec 2026 01:16:45 +0100
Subject: [PATCH 2/2] drm/nouveau/hwmon: hide pwm1_enable and make pwm1
 read-only when fan mode is unavailable
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-fix-gp100-hwmon-pwm-v1-2-62f07d557329@tuta.io>
References: <20261206-fix-gp100-hwmon-pwm-v1-0-62f07d557329@tuta.io>
In-Reply-To: <20261206-fix-gp100-hwmon-pwm-v1-0-62f07d557329@tuta.io>
To: Lyude Paul <lyude@redhat.com>, Danilo Krummrich <dakr@kernel.org>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: dri-devel@lists.freedesktop.org, nouveau@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, Jakub Ludera <jakub_ludera@tuta.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796516212; l=1498;
 i=jakub_ludera@tuta.io; s=20261205; h=from:subject:message-id;
 bh=W1LWfppzmr0wNHpwJTZNNxjbrVbi6rlez9IHxsz68TE=;
 b=k3vocuSMZOfYHVvwl+6P2iQSPFLG9VEh60N1AXnQlSNvOgb/juwlbadYbGsQXvLW+rKAq/k+K
 SL0Ui1q/iPmAp60omJwENFscRAJRU3i+LWIZkQ8qjcAjLrf5RXQeQf2
X-Developer-Key: i=jakub_ludera@tuta.io; a=ed25519;
 pk=PUqucmFLe292OYjR65M4jI5TnRJKljObf0+4MHb+N7c=
X-Endpoint-Received: by B4 Relay for jakub_ludera@tuta.io/20261205 with auth_id=1760
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When fan management is controlled by the GPU's VBIOS/PREOS PMU
firmware, nvkm_therm_fan_mode() rejects software mode changes and
leaves NVKM_THERM_ATTR_FAN_MODE at -1 (NVKM_THERM_CTRL_NONE).

Exposing -1 through pwm1_enable violates the hwmon sysfs ABI, and
exposing pwm1 as writable when mode is -1 causes all writes to fail
with -EINVAL. Check NVKM_THERM_ATTR_FAN_MODE in
nouveau_pwm_is_visible() to hide pwm1_enable and expose pwm1 as
read-only (0444) when software fan mode control is unavailable.

Signed-off-by: Jakub Ludera <jakub_ludera@tuta.io>
---
 drivers/gpu/drm/nouveau/nouveau_hwmon.c | 6 +++++-
 1 file changed, 5 insertions(+), 1 deletion(-)

diff --git a/drivers/gpu/drm/nouveau/nouveau_hwmon.c b/drivers/gpu/drm/nouveau/nouveau_hwmon.c
index 726397ab035d..264b1f028d47 100644
--- a/drivers/gpu/drm/nouveau/nouveau_hwmon.c
+++ b/drivers/gpu/drm/nouveau/nouveau_hwmon.c
@@ -297,15 +297,19 @@ nouveau_pwm_is_visible(const void *data, u32 attr, int channel)
 {
 	struct nouveau_drm *drm = nouveau_drm((struct drm_device *)data);
 	struct nvkm_therm *therm = nvxx_therm(drm);
+	int mode;
 
 	if (!therm || !therm->attr_get || !therm->fan_get ||
 	    therm->fan_get(therm) < 0)
 		return 0;
 
+	mode = therm->attr_get(therm, NVKM_THERM_ATTR_FAN_MODE);
+
 	switch (attr) {
 	case hwmon_pwm_enable:
+		return mode < 0 ? 0 : 0644;
 	case hwmon_pwm_input:
-		return 0644;
+		return mode < 0 ? 0444 : 0644;
 	default:
 		return 0;
 	}

-- 
2.56.1

