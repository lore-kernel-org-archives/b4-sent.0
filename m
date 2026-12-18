From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Fri, 18 Dec 2026 15:48:26 +0000
Subject: [PATCH v2] drm/exynos: Remove conflicting framebuffers before
 registering
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-drm-exynos-aperture-remove-v2-1-8d86649ed765@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMTQ6CMBAG0KuQWTsJlJ80XsW4aOFTakJLZoBgC
 He36vJt3kEKCVC6FgcJtqAhxQxzKagfXXyCw5BNpjRdZSrLg0yM/R2TspshyypgwZQ2sLNNU/v
 Wdi085WAWPML+y2/3v3X1L/TLd6Tz/ACcdgcofgAAAA==
X-Change-ID: 20261218-drm-exynos-aperture-remove-a8443b5865eb
To: simona@ffwll.ch, sw0312.kim@samsung.com, airlied@gmail.com, 
 krzk@kernel.org, inki.dae@samsung.com, kyungmin.park@samsung.com
Cc: peter.griffin@linaro.org, linux-samsung-soc@vger.kernel.org, 
 dri-devel@lists.freedesktop.org, linux-kernel@vger.kernel.org, 
 alim.akhtar@samsung.com
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797608906; l=2589;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=pqtFO1aDA2Z89IsYMYCXSZiGKbt/bOQso5mkB+wWQMc=;
 b=eteKdQPkZWzIkXb6TePRZ0dRZszztRDNPu8zXT8fp632DZJevXR0ifEbttguD9W1nq0fT98QE
 NW2fBPSuJjUBtwa3b+9jsq3/ZuO+Dhu7va2qmnibkbXlHAydPFXmvA/
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When booting an Exynos platform with a bootloader-provided framebuffer
(e.g. simpledrm via simple-framebuffer), exynos_drm_bind() currently
registers its DRM device without removing conflicting firmware
framebuffers, leaving two DRM devices claiming the display.

Call aperture_remove_all_conflicting_devices() after all components have
bound and before drm_dev_register(), but only when at least one physical
Exynos display CRTC (EXYNOS_DISPLAY_TYPE_LCD or EXYNOS_DISPLAY_TYPE_HDMI)
has been registered. This avoids tearing down an active firmware
framebuffer when exynos_drm_bind() only binds virtual VIDI or
non-display accelerator components (such as G2D or GSC).

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
Changes in v2:
- Only call aperture_remove_all_conflicting_devices() when at least one
  physical display CRTC (EXYNOS_DISPLAY_TYPE_LCD or
  EXYNOS_DISPLAY_TYPE_HDMI) is bound, avoiding tearing down the active
  firmware framebuffer when only virtual VIDI or non-display accelerators
  (such as G2D or GSC) bind.
- Link to v1: https://lore.kernel.org/r/20261218-drm-exynos-aperture-remove-v1-1-f8a2977016e8@gmail.com
---
 drivers/gpu/drm/exynos/exynos_drm_drv.c | 9 +++++++++
 1 file changed, 9 insertions(+)

diff --git a/drivers/gpu/drm/exynos/exynos_drm_drv.c b/drivers/gpu/drm/exynos/exynos_drm_drv.c
index 9ee3008..ad8cc6a 100644
--- a/drivers/gpu/drm/exynos/exynos_drm_drv.c
+++ b/drivers/gpu/drm/exynos/exynos_drm_drv.c
@@ -7,6 +7,7 @@
  *	Seung-Woo Kim <sw0312.kim@samsung.com>
  */
 
+#include <linux/aperture.h>
 #include <linux/component.h>
 #include <linux/dma-mapping.h>
 #include <linux/platform_device.h>
@@ -24,6 +25,7 @@
 #include <drm/drm_vblank.h>
 #include <drm/exynos_drm.h>
 
+#include "exynos_drm_crtc.h"
 #include "exynos_drm_drv.h"
 #include "exynos_drm_fb.h"
 #include "exynos_drm_fbdev.h"
@@ -282,6 +284,13 @@ static int exynos_drm_bind(struct device *dev)
 	/* init kms poll for handling hpd */
 	drm_kms_helper_poll_init(drm);
 
+	if (!IS_ERR(exynos_drm_crtc_get_by_type(drm, EXYNOS_DISPLAY_TYPE_LCD)) ||
+	    !IS_ERR(exynos_drm_crtc_get_by_type(drm, EXYNOS_DISPLAY_TYPE_HDMI))) {
+		ret = aperture_remove_all_conflicting_devices(exynos_drm_driver.name);
+		if (ret)
+			goto err_cleanup_poll;
+	}
+
 	/* register the DRM device */
 	ret = drm_dev_register(drm, 0);
 	if (ret < 0)

---
base-commit: c4edc0fc0f5d6878548448c593fe115ab25d00fa
change-id: 20261218-drm-exynos-aperture-remove-a8443b5865eb

Best regards,
--  
Jiang Tianyou <jiangtianyou189@gmail.com>

