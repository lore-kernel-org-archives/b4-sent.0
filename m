From: Petr Hodina <petr.hodina@protonmail.com>
Date: Thu, 24 Dec 2026 11:00:37 +0100
Subject: [PATCH 2/2] drm/msm/dpu: stop the timing engines the bootloader
 left running
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-beryllium-dpu-v1-2-0b1ce731df8f@protonmail.com>
References: <20261224-beryllium-dpu-v1-0-0b1ce731df8f@protonmail.com>
In-Reply-To: <20261224-beryllium-dpu-v1-0-0b1ce731df8f@protonmail.com>
To: Bjorn Andersson <andersson@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, 
 Rob Clark <robin.clark@oss.qualcomm.com>, 
 Dmitry Baryshkov <lumag@kernel.org>, 
 Abhinav Kumar <abhinav.kumar@linux.dev>, 
 Jessica Zhang <jesszhan0024@gmail.com>, Sean Paul <sean@poorly.run>, 
 Marijn Suijten <marijn.suijten@somainline.org>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: linux-arm-msm@vger.kernel.org, linux-clk@vger.kernel.org, 
 dri-devel@lists.freedesktop.org, freedreno@lists.freedesktop.org, 
 David Heidelberg <david@ixit.cz>, Petr Hodina <petr.hodina@protonmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798106441; l=2452;
 i=petr.hodina@protonmail.com; s=20260107; h=from:subject:message-id;
 bh=5GMWcteQa3dZ76qTlOuwgDmaPCb6whzLpxDmyRpaMOk=;
 b=6v2QLko5aWHlITmZQTgc4pSXBPC4bsM783t09Un0+/RXpGEKFsOJaZShUQMuQgLQr6T0HfIeP
 Cl3ya2rFAVxBNcfW8u+L8mVW4tRXVoiSuYhO99aJ7r0849VXfXMb0e5
X-Developer-Key: i=petr.hodina@protonmail.com; a=ed25519;
 pk=3QaVc6AaAu1IsyyH86+LIOOFhD7kCws8Xhe+wwyE7Bg=
X-Endpoint-Received: by B4 Relay for petr.hodina@protonmail.com/20260107 with auth_id=594
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Some bootloaders, e.g. the one on the Xiaomi Poco F1 (SDM845), hand
over with an INTF timing engine still sending frames to the DSI host.
The host and PHY are then set up under a running stream, so panel reads
fail and the link collects FIFO errors.

Stop every running timing engine when the DPU initialises, before any
modeset touches the interfaces, and wait for it to finish the frame it
is sending.

Signed-off-by: Petr Hodina <petr.hodina@protonmail.com>
---
 drivers/gpu/drm/msm/disp/dpu1/dpu_kms.c | 36 +++++++++++++++++++++++++++++++++
 1 file changed, 36 insertions(+)

diff --git a/drivers/gpu/drm/msm/disp/dpu1/dpu_kms.c b/drivers/gpu/drm/msm/disp/dpu1/dpu_kms.c
index 63ced16ff436..71272079a62f 100644
--- a/drivers/gpu/drm/msm/disp/dpu1/dpu_kms.c
+++ b/drivers/gpu/drm/msm/disp/dpu1/dpu_kms.c
@@ -11,6 +11,7 @@
 
 #include <linux/debugfs.h>
 #include <linux/dma-buf.h>
+#include <linux/iopoll.h>
 #include <linux/of_irq.h>
 #include <linux/pm_domain.h>
 #include <linux/pm_opp.h>
@@ -1168,6 +1169,39 @@ static void dpu_kms_setup_dp_phy_intf_sel(struct dpu_kms *dpu_kms)
 						     (unsigned int[]){ 1, 2, });
 }
 
+static bool dpu_kms_intf_is_running(struct dpu_hw_intf *intf)
+{
+	struct dpu_hw_intf_status status = {};
+
+	intf->ops.get_status(intf, &status);
+
+	return status.is_en;
+}
+
+static void dpu_kms_stop_running_intfs(struct dpu_kms *dpu_kms)
+{
+	for (int i = INTF_0; i < INTF_MAX; i++) {
+		struct dpu_hw_intf *intf = dpu_rm_get_intf(&dpu_kms->rm, i);
+		bool running;
+
+		if (!intf || !intf->ops.get_status || !intf->ops.enable_timing)
+			continue;
+
+		if (!dpu_kms_intf_is_running(intf))
+			continue;
+
+		drm_dbg_kms(dpu_kms->dev, "stopping INTF_%d left running by the bootloader\n",
+			    i - INTF_0);
+		intf->ops.enable_timing(intf, 0);
+
+		/* the engine stops at the end of the frame it is sending */
+		if (read_poll_timeout(dpu_kms_intf_is_running, running, !running,
+				      1000, 100 * USEC_PER_MSEC, false, intf))
+			drm_warn(dpu_kms->dev, "INTF_%d did not stop\n",
+				 i - INTF_0);
+	}
+}
+
 static int dpu_kms_hw_init(struct dpu_kms *dpu_kms)
 {
 	struct drm_device *dev = dpu_kms->dev;
@@ -1279,6 +1313,8 @@ static int dpu_kms_hw_init(struct dpu_kms *dpu_kms)
 		goto err_mmu_destroy;
 	}
 
+	dpu_kms_stop_running_intfs(dpu_kms);
+
 	dev->mode_config.min_width = 0;
 	dev->mode_config.min_height = 0;
 

-- 
2.56.1

