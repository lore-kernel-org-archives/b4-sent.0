From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sat, 26 Dec 2026 11:48:30 +0000
Subject: [PATCH 2/2] drm/exynos: dpi: Tie panel reference lifetime to
 device probe
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-drm-exynos-dpi-lifecycle-v1-2-caa6323f5202@gmail.com>
References: <20261226-drm-exynos-dpi-lifecycle-v1-0-caa6323f5202@gmail.com>
In-Reply-To: <20261226-drm-exynos-dpi-lifecycle-v1-0-caa6323f5202@gmail.com>
To: sw0312.kim@samsung.com, krzk@kernel.org, inki.dae@samsung.com, 
 airlied@gmail.com, simona@ffwll.ch, alim.akhtar@samsung.com
Cc: dri-devel@lists.freedesktop.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-samsung-soc@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285709; l=2315;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=c5g5XCVPJR7MX9CFjGaYn0cHqhcZpAo39GZIlsgT7UI=;
 b=70KrC9wOL4eIrGR+9D9esb+qCbuctsSG0II8Z9lvosPfGj2j9cub/MkrWQB9yJccuHZgT3fOA
 umswjb+QGh2Bi/blfzBypqbHxMEOwU8T8altD1lugmg8kC1ehTyc8f0
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

exynos_dpi_probe() acquires a panel reference via of_drm_find_panel()
(which calls drm_panel_get()), but releases it in exynos_dpi_remove(),
which is called from fimd_unbind() and decon_unbind() rather than the
platform driver's remove path.

This lifetime mismatch causes two bugs:
1. If component_add() fails or the device is removed without binding,
   exynos_dpi_remove() never runs and the panel reference leaks.
2. If the component unbinds and later rebinds while the device stays
   probed, exynos_dpi_remove() drops the reference without clearing
   ctx->panel, leaving a dangling pointer and causing a double-put on
   the next unbind.

Register a kCFI-safe devm action in exynos_dpi_probe() to release
ctx->panel on device teardown (or probe failure) and drop the
drm_panel_put() call from exynos_dpi_remove(). Include <linux/device.h>
for devm_add_action_or_reset().

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 drivers/gpu/drm/exynos/exynos_drm_dpi.c | 14 +++++++++++---
 1 file changed, 11 insertions(+), 3 deletions(-)

diff --git a/drivers/gpu/drm/exynos/exynos_drm_dpi.c b/drivers/gpu/drm/exynos/exynos_drm_dpi.c
index a489322..b8853cb 100644
--- a/drivers/gpu/drm/exynos/exynos_drm_dpi.c
+++ b/drivers/gpu/drm/exynos/exynos_drm_dpi.c
@@ -7,6 +7,7 @@
  * Contacts: Andrzej Hajda <a.hajda@samsung.com>
 */
 
+#include <linux/device.h>
 #include <linux/of.h>
 #include <linux/of_graph.h>
 #include <linux/regulator/consumer.h>
@@ -222,6 +223,11 @@ int exynos_dpi_bind(struct drm_device *dev, struct drm_encoder *encoder)
 	return 0;
 }
 
+static void exynos_dpi_panel_put(void *data)
+{
+	drm_panel_put(data);
+}
+
 struct drm_encoder *exynos_dpi_probe(struct device *dev)
 {
 	struct exynos_dpi *ctx;
@@ -246,6 +252,11 @@ struct drm_encoder *exynos_dpi_probe(struct device *dev)
 		ctx->panel_node = NULL;
 		if (IS_ERR(ctx->panel))
 			return ERR_CAST(ctx->panel);
+
+		ret = devm_add_action_or_reset(dev, exynos_dpi_panel_put,
+					       ctx->panel);
+		if (ret)
+			return ERR_PTR(ret);
 	}
 
 	return &ctx->encoder;
@@ -257,8 +268,5 @@ int exynos_dpi_remove(struct drm_encoder *encoder)
 
 	exynos_dpi_disable(&ctx->encoder);
 
-	if (ctx->panel)
-		drm_panel_put(ctx->panel);
-
 	return 0;
 }

-- 
2.98.0

