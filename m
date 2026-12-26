From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sat, 26 Dec 2026 11:48:29 +0000
Subject: [PATCH 1/2] drm/exynos: dpi: Fix OF node refcount leak for
 panel_node
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-drm-exynos-dpi-lifecycle-v1-1-caa6323f5202@gmail.com>
References: <20261226-drm-exynos-dpi-lifecycle-v1-0-caa6323f5202@gmail.com>
In-Reply-To: <20261226-drm-exynos-dpi-lifecycle-v1-0-caa6323f5202@gmail.com>
To: sw0312.kim@samsung.com, krzk@kernel.org, inki.dae@samsung.com, 
 airlied@gmail.com, simona@ffwll.ch, alim.akhtar@samsung.com
Cc: dri-devel@lists.freedesktop.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-samsung-soc@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285709; l=1334;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=XeLUVUO81gUa5OOJWm26R34jZM8TRIVvnImuWv+Dr6Y=;
 b=LWrLJEehFiVW9z4QYZVET+QD81kV80cpj/LRKPptIPD3LIVkdn0TPoPDEOyOarRMLQY6pBadv
 IpQv9Qe233KB2tBcOemUmymLLB4odxrTnC7v3Nz9EGLJN/HxyNzb3hy
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

exynos_dpi_parse_dt() acquires a reference to ctx->panel_node via
of_graph_get_remote_node(), but exynos_dpi_probe() never drops it on
any path: parse errors (-ENOMEM or of_get_videomode() failure),
of_drm_find_panel() errors (including -EPROBE_DEFER), display-timings
with a remote panel node, or normal probe success.

ctx->panel_node is never used after of_drm_find_panel(). Call
of_node_put(ctx->panel_node) on the parse-error path and immediately
after of_drm_find_panel(), clearing the pointer to NULL.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 drivers/gpu/drm/exynos/exynos_drm_dpi.c | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/drivers/gpu/drm/exynos/exynos_drm_dpi.c b/drivers/gpu/drm/exynos/exynos_drm_dpi.c
index 53b012a..a489322 100644
--- a/drivers/gpu/drm/exynos/exynos_drm_dpi.c
+++ b/drivers/gpu/drm/exynos/exynos_drm_dpi.c
@@ -235,12 +235,15 @@ struct drm_encoder *exynos_dpi_probe(struct device *dev)
 
 	ret = exynos_dpi_parse_dt(ctx);
 	if (ret < 0) {
+		of_node_put(ctx->panel_node);
 		devm_kfree(dev, ctx);
 		return NULL;
 	}
 
 	if (ctx->panel_node) {
 		ctx->panel = of_drm_find_panel(ctx->panel_node);
+		of_node_put(ctx->panel_node);
+		ctx->panel_node = NULL;
 		if (IS_ERR(ctx->panel))
 			return ERR_CAST(ctx->panel);
 	}

-- 
2.98.0

