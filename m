From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sat, 26 Dec 2026 11:48:21 +0000
Subject: [PATCH 2/2] drm/exynos: fimd: Check exynos_dpi_bind() return value
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-drm-exynos-fimd-fixes-v1-2-0926487bf05e@gmail.com>
References: <20261226-drm-exynos-fimd-fixes-v1-0-0926487bf05e@gmail.com>
In-Reply-To: <20261226-drm-exynos-fimd-fixes-v1-0-0926487bf05e@gmail.com>
To: sw0312.kim@samsung.com, krzk@kernel.org, simona@ffwll.ch, 
 airlied@gmail.com, inki.dae@samsung.com, alim.akhtar@samsung.com
Cc: linux-arm-kernel@lists.infradead.org, linux-samsung-soc@vger.kernel.org, 
 linux-kernel@vger.kernel.org, dri-devel@lists.freedesktop.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285699; l=1373;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=FKRbk3Q6vrc0EJVpir1wHhISQg04nV/5KNa4wg7XGzg=;
 b=Thzimaa1q9hLAZid184vuwtxUrt+4Y+AlyWe4FMFSPNaYrIvwC3xTEd0uzxcm18DSpdRijA7D
 mZSbcmVWVpxBg/X9jDkNf9nsUdbnS11CNcUIahkzFn+CtfsiWqAue/Y
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

fimd_bind() ignores the return value of exynos_dpi_bind(), allowing
bind to succeed with an uninitialized or connector-less encoder when
drm_encoder_init(), exynos_drm_set_possible_crtcs(), or
exynos_dpi_create_connector() fails.

Propagate the error from exynos_dpi_bind(). Do not call
exynos_dpi_remove() on error here because ctx->panel's reference is
acquired during fimd_probe() and releasing it during bind failure would
leave a dangling pointer and cause a double-put on rebind; instead,
exynos_drm_bind() cleans up DRM mode objects via
drm_mode_config_cleanup().

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 drivers/gpu/drm/exynos/exynos_drm_fimd.c | 7 +++++--
 1 file changed, 5 insertions(+), 2 deletions(-)

diff --git a/drivers/gpu/drm/exynos/exynos_drm_fimd.c b/drivers/gpu/drm/exynos/exynos_drm_fimd.c
index 1b05dc3..22f6faa 100644
--- a/drivers/gpu/drm/exynos/exynos_drm_fimd.c
+++ b/drivers/gpu/drm/exynos/exynos_drm_fimd.c
@@ -1148,8 +1148,11 @@ static int fimd_bind(struct device *dev, struct device *master, void *data)
 		ctx->crtc->pipe_clk = &ctx->dp_clk;
 	}
 
-	if (ctx->encoder)
-		exynos_dpi_bind(drm_dev, ctx->encoder);
+	if (ctx->encoder) {
+		ret = exynos_dpi_bind(drm_dev, ctx->encoder);
+		if (ret)
+			return ret;
+	}
 
 	if (is_drm_iommu_supported(drm_dev)) {
 		int ret;

-- 
2.98.0

