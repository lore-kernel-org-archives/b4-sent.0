From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sat, 26 Dec 2026 11:48:02 +0000
Subject: [PATCH 3/3] drm/exynos: dpi: Clean up encoder on possible_crtcs
 failure
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-drm-exynos-decon7-fixes-v1-3-96addf831c89@gmail.com>
References: <20261226-drm-exynos-decon7-fixes-v1-0-96addf831c89@gmail.com>
In-Reply-To: <20261226-drm-exynos-decon7-fixes-v1-0-96addf831c89@gmail.com>
To: sw0312.kim@samsung.com, alim.akhtar@samsung.com, inki.dae@samsung.com, 
 airlied@gmail.com, krzk@kernel.org, simona@ffwll.ch
Cc: dri-devel@lists.freedesktop.org, linux-samsung-soc@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285679; l=1268;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=TCdakzMC4trH2bewvdoD/ZmfoUMS+jNNT26V0Q29nyk=;
 b=UEoXPaRP8vlf0HVbtVEAgBqQg8+8qWiY1TTq56GBmyhbNdSfQ6RdRpU3SqwI3HjzohRY/A6u4
 qOJ+qBFpE/UDGrg+xSkvq8sFiMx7QaLn+ZRfgarfsTIy4U9CDcngi8W
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In exynos_dpi_bind(), if exynos_drm_set_possible_crtcs() fails after
drm_encoder_init() succeeds, exynos_dpi_bind() returns the error
without calling drm_encoder_cleanup(). If a caller ignores the return
value (as fimd_bind() currently does), the encoder stays registered
with possible_crtcs == 0 and no connector until DRM teardown.

Match the exynos_dpi_create_connector() error path immediately below by
calling drm_encoder_cleanup(encoder) before returning.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 drivers/gpu/drm/exynos/exynos_drm_dpi.c | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/drivers/gpu/drm/exynos/exynos_drm_dpi.c b/drivers/gpu/drm/exynos/exynos_drm_dpi.c
index 53b012a..618bc98 100644
--- a/drivers/gpu/drm/exynos/exynos_drm_dpi.c
+++ b/drivers/gpu/drm/exynos/exynos_drm_dpi.c
@@ -208,8 +208,10 @@ int exynos_dpi_bind(struct drm_device *dev, struct drm_encoder *encoder)
 	drm_encoder_helper_add(encoder, &exynos_dpi_encoder_helper_funcs);
 
 	ret = exynos_drm_set_possible_crtcs(encoder, EXYNOS_DISPLAY_TYPE_LCD);
-	if (ret < 0)
+	if (ret < 0) {
+		drm_encoder_cleanup(encoder);
 		return ret;
+	}
 
 	ret = exynos_dpi_create_connector(encoder);
 	if (ret) {

-- 
2.98.0

