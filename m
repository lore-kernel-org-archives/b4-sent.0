From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Fri, 18 Dec 2026 15:22:11 +0000
Subject: [PATCH] drm/exynos: Remove conflicting framebuffers before
 registering
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-drm-exynos-aperture-remove-v1-1-f8a2977016e8@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ6CMBAF0KuQWTuJLcSIVzEuKP3VmtCSGSAYw
 t0tunybt5FCIpRu1UaCJWrMqcCcKupfXXqCoy8me7YXY82VvQyM9ZOycjdCplnAgiEv4ADfWNe
 6OtQtlWAUhLj+8vvjb53dG/10jLTvXwlYdKV+AAAA
X-Change-ID: 20261218-drm-exynos-aperture-remove-fed42b9b3f39
To: sw0312.kim@samsung.com, airlied@gmail.com, inki.dae@samsung.com, 
 kyungmin.park@samsung.com, krzk@kernel.org, simona@ffwll.ch
Cc: dri-devel@lists.freedesktop.org, linux-kernel@vger.kernel.org, 
 peter.griffin@linaro.org, alim.akhtar@samsung.com, 
 linux-samsung-soc@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797607330; l=1625;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=8VNcD9QwrC336GTTCdGVPlfk1CSKIOOX9Ns6aHfabCo=;
 b=iuklaBaVP84gs/18jf77IfwfQ6XHG4p0HuRdG/w15SQoiHNQkSJrsiFeShO6V1Ue76ozR+nq6
 IIiKoqI9ZAuBwStqMvjhwZao3tsVe9hmQ9yPzQrn4IHgT4sZRKeQ1yw
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When booting an Exynos platform with a bootloader-provided framebuffer
(e.g. simpledrm via simple-framebuffer), exynos_drm_bind() currently
registers its DRM device without removing conflicting firmware
framebuffers, leaving two DRM devices claiming the display.

Call aperture_remove_all_conflicting_devices() after all components have
bound and before drm_dev_register(), matching other platform DRM drivers
such as mediatek and sun4i.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
drm/exynos: Remove conflicting framebuffers before registering
---
 drivers/gpu/drm/exynos/exynos_drm_drv.c | 5 +++++
 1 file changed, 5 insertions(+)

diff --git a/drivers/gpu/drm/exynos/exynos_drm_drv.c b/drivers/gpu/drm/exynos/exynos_drm_drv.c
index 9ee3008..2a4b889 100644
--- a/drivers/gpu/drm/exynos/exynos_drm_drv.c
+++ b/drivers/gpu/drm/exynos/exynos_drm_drv.c
@@ -7,6 +7,7 @@
  *	Seung-Woo Kim <sw0312.kim@samsung.com>
  */
 
+#include <linux/aperture.h>
 #include <linux/component.h>
 #include <linux/dma-mapping.h>
 #include <linux/platform_device.h>
@@ -282,6 +283,10 @@ static int exynos_drm_bind(struct device *dev)
 	/* init kms poll for handling hpd */
 	drm_kms_helper_poll_init(drm);
 
+	ret = aperture_remove_all_conflicting_devices(exynos_drm_driver.name);
+	if (ret)
+		goto err_cleanup_poll;
+
 	/* register the DRM device */
 	ret = drm_dev_register(drm, 0);
 	if (ret < 0)

---
base-commit: 09f8bfc748cc3f22440df4af1d1ac8f6533d89ad
change-id: 20261218-drm-exynos-aperture-remove-fed42b9b3f39

Best regards,
--  
Jiang Tianyou <jiangtianyou189@gmail.com>

