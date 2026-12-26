From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sat, 26 Dec 2026 11:48:01 +0000
Subject: [PATCH 2/3] drm/exynos: decon7: Check exynos_dpi_bind() return and
 fix cleanup
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-drm-exynos-decon7-fixes-v1-2-96addf831c89@gmail.com>
References: <20261226-drm-exynos-decon7-fixes-v1-0-96addf831c89@gmail.com>
In-Reply-To: <20261226-drm-exynos-decon7-fixes-v1-0-96addf831c89@gmail.com>
To: sw0312.kim@samsung.com, alim.akhtar@samsung.com, inki.dae@samsung.com, 
 airlied@gmail.com, krzk@kernel.org, simona@ffwll.ch
Cc: dri-devel@lists.freedesktop.org, linux-samsung-soc@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285679; l=1487;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=FeVxXauiUjP/Kk1ID9UwVDsD9wCQU+GT64yqxsOI68Q=;
 b=TcyBN9ltOV/5vqC/lilGiLSDS/H6KoMCLq3hAEhkrxSRUYF0gXgD+J8cI9hFcjrFvPqkzECsT
 N305CLumW42Ao9hCKyNXCp3n423O6X/4UYkiFDjj53jV25Dc5YYiLqY
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

decon_bind() ignores the return value of exynos_dpi_bind() and returns
early without calling decon_ctx_remove(ctx) when exynos_plane_init()
fails, unlike the exynos_drm_crtc_create() failure path immediately
below.

Propagate errors from exynos_dpi_bind() and call decon_ctx_remove(ctx)
on both failure paths so driver context resources are cleaned up
consistently.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 drivers/gpu/drm/exynos/exynos7_drm_decon.c | 13 ++++++++++---
 1 file changed, 10 insertions(+), 3 deletions(-)

diff --git a/drivers/gpu/drm/exynos/exynos7_drm_decon.c b/drivers/gpu/drm/exynos/exynos7_drm_decon.c
index fade2d6..7f0214e 100644
--- a/drivers/gpu/drm/exynos/exynos7_drm_decon.c
+++ b/drivers/gpu/drm/exynos/exynos7_drm_decon.c
@@ -642,8 +642,10 @@ static int decon_bind(struct device *dev, struct device *master, void *data)
 
 		ret = exynos_plane_init(drm_dev, &ctx->planes[i], i,
 					&ctx->configs[i]);
-		if (ret)
+		if (ret) {
+			decon_ctx_remove(ctx);
 			return ret;
+		}
 	}
 
 	exynos_plane = &ctx->planes[DEFAULT_WIN];
@@ -654,8 +656,13 @@ static int decon_bind(struct device *dev, struct device *master, void *data)
 		return PTR_ERR(ctx->crtc);
 	}
 
-	if (ctx->encoder)
-		exynos_dpi_bind(drm_dev, ctx->encoder);
+	if (ctx->encoder) {
+		ret = exynos_dpi_bind(drm_dev, ctx->encoder);
+		if (ret) {
+			decon_ctx_remove(ctx);
+			return ret;
+		}
+	}
 
 	return 0;
 

-- 
2.98.0

