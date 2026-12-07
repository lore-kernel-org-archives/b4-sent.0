From: Jakub Ludera <jakub_ludera@tuta.io>
Date: Mon, 07 Dec 2026 02:05:59 +0100
Subject: [PATCH] drm/nouveau/hwmon: propagate error codes from sensor
 readbacks
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-hwmon-propagate-errors-v1-1-8b66429176fb@tuta.io>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMTQ6CQAxA4auQrm0yVMGEqxAX41ChJs5MWn5MC
 Hd31OW3eG8HYxU26KodlFcxSbGgPlUQJh9HRhmKgRy1NbkrTtsrRcyash/9zMiqSQ2HpqHzxTs
 K3EKJs/JD3r9xf/vblvuTw/y9wXF8ADxcEHl6AAAA
X-Change-ID: 20261207-hwmon-propagate-errors-d55234a02ce6
To: Lyude Paul <lyude@redhat.com>, Danilo Krummrich <dakr@kernel.org>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: dri-devel@lists.freedesktop.org, nouveau@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, Jakub Ludera <jakub_ludera@tuta.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796605559; l=4170;
 i=jakub_ludera@tuta.io; s=20261205; h=from:subject:message-id;
 bh=2tazkLFLp/3849iMqLOTqi8Hb5VPOyWzwFmBt1c3P5A=;
 b=Leu19WMZ0Mefsqzb3gM2kAfMX2GW5Nf6cAq6xX9I+1Z1zA1y+evXHHY/X+pjUnq//Vv3BCTDA
 6eFojzAteORAPa5KgWke0f/d4nILyES/TMHoU69DEIOmTBaaC/1U+pQ
X-Developer-Key: i=jakub_ludera@tuta.io; a=ed25519;
 pk=PUqucmFLe292OYjR65M4jI5TnRJKljObf0+4MHb+N7c=
X-Endpoint-Received: by B4 Relay for jakub_ludera@tuta.io/20261205 with auth_id=1760
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The nvkm sensor readback helpers (nvkm_therm_temp_get(),
nvkm_therm_fan_sense(), nvkm_volt_get(), therm->fan_get(), and
nvkm_iccsense_read_all()) all return negative errno values on failure.

Currently, nouveau_temp_read() and nouveau_in_read() store the negative
error code directly into *val while still returning 0, and the fan,
PWM, and power read callbacks assign the negative return value to *val
without checking for errors. As a result, userspace receives bogus
negative sensor readings instead of a proper sysfs read error.

Check for negative return values across all sensor input readbacks and
propagate the error code directly to the hwmon core.

Signed-off-by: Jakub Ludera <jakub_ludera@tuta.io>
---
 drivers/gpu/drm/nouveau/nouveau_hwmon.c | 26 +++++++++++++++++++++-----
 1 file changed, 21 insertions(+), 5 deletions(-)

diff --git a/drivers/gpu/drm/nouveau/nouveau_hwmon.c b/drivers/gpu/drm/nouveau/nouveau_hwmon.c
index 726397ab035d..a3787939c3f0 100644
--- a/drivers/gpu/drm/nouveau/nouveau_hwmon.c
+++ b/drivers/gpu/drm/nouveau/nouveau_hwmon.c
@@ -378,7 +378,9 @@ nouveau_temp_read(struct device *dev, u32 attr, int channel, long *val)
 		if (drm_dev->switch_power_state != DRM_SWITCH_POWER_ON)
 			return -EINVAL;
 		ret = nvkm_therm_temp_get(therm);
-		*val = ret < 0 ? ret : (ret * 1000);
+		if (ret < 0)
+			return ret;
+		*val = ret * 1000;
 		break;
 	case hwmon_temp_max:
 		*val = therm->attr_get(therm, NVKM_THERM_ATTR_THRS_DOWN_CLK)
@@ -417,6 +419,7 @@ nouveau_fan_read(struct device *dev, u32 attr, int channel, long *val)
 	struct drm_device *drm_dev = dev_get_drvdata(dev);
 	struct nouveau_drm *drm = nouveau_drm(drm_dev);
 	struct nvkm_therm *therm = nvxx_therm(drm);
+	int ret;
 
 	if (!therm)
 		return -EOPNOTSUPP;
@@ -425,7 +428,10 @@ nouveau_fan_read(struct device *dev, u32 attr, int channel, long *val)
 	case hwmon_fan_input:
 		if (drm_dev->switch_power_state != DRM_SWITCH_POWER_ON)
 			return -EINVAL;
-		*val = nvkm_therm_fan_sense(therm);
+		ret = nvkm_therm_fan_sense(therm);
+		if (ret < 0)
+			return ret;
+		*val = ret;
 		break;
 	default:
 		return -EOPNOTSUPP;
@@ -450,7 +456,9 @@ nouveau_in_read(struct device *dev, u32 attr, int channel, long *val)
 		if (drm_dev->switch_power_state != DRM_SWITCH_POWER_ON)
 			return -EINVAL;
 		ret = nvkm_volt_get(volt);
-		*val = ret < 0 ? ret : (ret / 1000);
+		if (ret < 0)
+			return ret;
+		*val = ret / 1000;
 		break;
 	case hwmon_in_min:
 		*val = volt->min_uv > 0 ? (volt->min_uv / 1000) : -ENODEV;
@@ -471,6 +479,7 @@ nouveau_pwm_read(struct device *dev, u32 attr, int channel, long *val)
 	struct drm_device *drm_dev = dev_get_drvdata(dev);
 	struct nouveau_drm *drm = nouveau_drm(drm_dev);
 	struct nvkm_therm *therm = nvxx_therm(drm);
+	int ret;
 
 	if (!therm || !therm->attr_get || !therm->fan_get)
 		return -EOPNOTSUPP;
@@ -482,7 +491,10 @@ nouveau_pwm_read(struct device *dev, u32 attr, int channel, long *val)
 	case hwmon_pwm_input:
 		if (drm_dev->switch_power_state != DRM_SWITCH_POWER_ON)
 			return -EINVAL;
-		*val = therm->fan_get(therm);
+		ret = therm->fan_get(therm);
+		if (ret < 0)
+			return ret;
+		*val = ret;
 		break;
 	default:
 		return -EOPNOTSUPP;
@@ -497,6 +509,7 @@ nouveau_power_read(struct device *dev, u32 attr, int channel, long *val)
 	struct drm_device *drm_dev = dev_get_drvdata(dev);
 	struct nouveau_drm *drm = nouveau_drm(drm_dev);
 	struct nvkm_iccsense *iccsense = nvxx_iccsense(drm);
+	int ret;
 
 	if (!iccsense)
 		return -EOPNOTSUPP;
@@ -505,7 +518,10 @@ nouveau_power_read(struct device *dev, u32 attr, int channel, long *val)
 	case hwmon_power_input:
 		if (drm_dev->switch_power_state != DRM_SWITCH_POWER_ON)
 			return -EINVAL;
-		*val = nvkm_iccsense_read_all(iccsense);
+		ret = nvkm_iccsense_read_all(iccsense);
+		if (ret < 0)
+			return ret;
+		*val = ret;
 		break;
 	case hwmon_power_max:
 		*val = iccsense->power_w_max;

---
base-commit: b5a1ab58fb6535064d79c26f3d53936e88769339
change-id: 20261207-hwmon-propagate-errors-d55234a02ce6

Best regards,
--  
Jakub Ludera <jakub_ludera@tuta.io>

