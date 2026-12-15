From: Karp Arabachyan <karpacho8@gmail.com>
Date: Tue, 15 Dec 2026 12:10:49 +0300
Subject: [PATCH 2/2] drm/mediatek: Wait for the mutex driver to bind
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-mtk-drm-probe-order-v1-2-67d5723e5fba@gmail.com>
References: <20261215-mtk-drm-probe-order-v1-0-67d5723e5fba@gmail.com>
In-Reply-To: <20261215-mtk-drm-probe-order-v1-0-67d5723e5fba@gmail.com>
To: Chun-Kuang Hu <chunkuang.hu@kernel.org>, 
 Philipp Zabel <p.zabel@pengutronix.de>, David Airlie <airlied@gmail.com>, 
 Simona Vetter <simona@ffwll.ch>, Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
Cc: Rex-BC Chen <rex-bc.chen@mediatek.com>, dri-devel@lists.freedesktop.org, 
 linux-mediatek@lists.infradead.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, stable@vger.kernel.org, 
 Karp Arabachyan <karpacho8@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797325850; l=1420;
 i=karpacho8@gmail.com; s=20261214; h=from:subject:message-id;
 bh=yrXrOFRkaFXCmZ5y0L+BTxDlq7KMm03jhJZoBouSoeg=;
 b=+mxbjC6VsPZX5a0vgsAEMtzKe2kOt6scg86bhoHRVW9Nnt5EaFkv4w/q0e3Pr/gut6Imz/qlY
 LjQTW+IE/HTBWEnmYLxxV+SOGgC9YG68ZMnKCRfI0OBIfXJVWVLxEzY
X-Developer-Key: i=karpacho8@gmail.com; a=ed25519;
 pk=isAeDsLzAggQuxLMx36bYb1MGG32Hqe0nigmU/noZRY=
X-Endpoint-Received: by B4 Relay for karpacho8@gmail.com/20261214 with auth_id=1881
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mtk_drm_bind() looks the mutex up by its device node and goes on as
soon as the device exists. The mutex is not a component, so its driver
may not have bound yet: it may be still to come in the probe order or
have deferred its own probe. mtk_crtc_create() then calls
mtk_mutex_get() on it, which dereferences the driver data the mutex
driver has not set yet.

Defer the bind until the mutex driver is bound, as it is already
deferred until the mutex device exists.

Fixes: e1e4f7fea375 ("soc / drm: mediatek: Move mtk mutex driver to soc folder")
Cc: stable@vger.kernel.org
Signed-off-by: Karp Arabachyan <karpacho8@gmail.com>
---
 drivers/gpu/drm/mediatek/mtk_drm_drv.c | 8 ++++++++
 1 file changed, 8 insertions(+)

diff --git a/drivers/gpu/drm/mediatek/mtk_drm_drv.c b/drivers/gpu/drm/mediatek/mtk_drm_drv.c
index b2bceab41..26417856c 100644
--- a/drivers/gpu/drm/mediatek/mtk_drm_drv.c
+++ b/drivers/gpu/drm/mediatek/mtk_drm_drv.c
@@ -639,6 +639,14 @@ static int mtk_drm_bind(struct device *dev)
 		return -EPROBE_DEFER;
 	}
 
+	/* The mutex is not a component: its driver may not be bound yet */
+	if (!device_is_bound(&pdev->dev)) {
+		dev_dbg(dev, "Waiting for disp-mutex driver %pOF\n",
+			private->mutex_node);
+		put_device(&pdev->dev);
+		return -EPROBE_DEFER;
+	}
+
 	private->mutex_dev = &pdev->dev;
 	private->mtk_drm_bound = true;
 	private->dev = dev;

-- 
2.53.0

