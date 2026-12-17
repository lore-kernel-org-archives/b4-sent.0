From: Alexandre Rapaille <arapaille@atlr-engineering.com>
Date: Thu, 17 Dec 2026 16:14:35 +0100
Subject: [PATCH v2] mmc: sdhci-msm: resume the controller before removing
 the host
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-sdhci-msm-remove-rpm-v2-1-518fcda59245@atlr-engineering.com>
X-B4-Tracking: v=1; b=H4sIAFr8I2sC/22PQQ6CMBBFr2K6dgytUNCV9zAsSjtADW1Ji42Gc
 HdbjDuXb/L/y5+VBPQaA7keVuIx6qCdTcCOByJHYQcErRITVjBOGa0gqFFqMMGAR+Migp8NNGd
 eU46yxEaSVJ099vq1a+/tl8Oze6BcsisnOhEQOi+sHPOpn1kyw8QoTE6onBh1WJx/78sizabfC
 P5/RKRAoapVU/BLVZeivIll8oB20BbTl3Y4SWdIu23bB6/m4IL3AAAA
X-Change-ID: 20261215-sdhci-msm-remove-rpm-836716ec4e8c
To: Adrian Hunter <adrian.hunter@intel.com>, Ulf Hansson <ulfh@kernel.org>
Cc: Pramod Gurav <pramod.gurav@linaro.org>, 
 Georgi Djakov <djakov@kernel.org>, 
 Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, linux-mmc@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, stable@vger.kernel.org, 
 Alexandre Rapaille <arapaille@atlr-engineering.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797520474; l=2427;
 i=arapaille@atlr-engineering.com; s=20261118; h=from:subject:message-id;
 bh=wUB12oKMh4ntNcj8oOtVA5kMjNoGJb0QkCqoB4/wzhw=;
 b=JpgKY2/AZwOVI5pFQmriZdqxLKoKdYifatBmsip0lAHQSVLJgMg6F0+JGIuewJkT2tsgMxOif
 VFx4kQY3XRWAI8RZjfFg6MNfncRPxK3xUMGGMaDmznWHfwdpu2ytcza
X-Developer-Key: i=arapaille@atlr-engineering.com; a=ed25519;
 pk=xskH/sIiNU/aZCeGeBB1TK/AuiG3MXlX0m2wMlbMl08=
X-Endpoint-Received: by B4 Relay for arapaille@atlr-engineering.com/20261118 with auth_id=1560
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver core drops its runtime PM reference before ->remove(), so an
idle host can be suspended, clocks off, when sdhci_msm_remove() reads
SDHCI_INT_STATUS and resets the controller. On msm8974 this unclocked
access warm-resets the SoC.

Take the runtime PM reference first. If the resume fails, treat the host
as dead so that neither the read nor the reset touches it.

Fixes: 67e6db113c90 ("mmc: sdhci-msm: Add pm_runtime and system PM support")
Cc: stable@vger.kernel.org
Signed-off-by: Alexandre Rapaille <arapaille@atlr-engineering.com>
---
Tested on a Fairphone 2 (msm8974) with next-20261127, whose sdhci-msm.c
is identical to next-20261214. The test unbinds and rebinds the driver
of the empty, polled SD slot every 0.5 s: without the patch the board
reset within 5 s in 3 runs out of 3; with v1, 3 runs of 10 minutes
(1574 cycles) completed with no reset and no warning. v2 passed the same
test: 2 runs of 10 minutes (1033 cycles), no reset.
---
Changes in v2:
- Skip the register read when pm_runtime_get_sync() fails (Konrad).
  sdhci_remove_host() still writes a few interrupt-enable registers on
  a dead host; that path is best effort.
- Link to v1: https://patch.msgid.link/20261216-sdhci-msm-remove-rpm-v1-1-57d8069574a4@atlr-engineering.com
---
 drivers/mmc/host/sdhci-msm.c | 8 +++++---
 1 file changed, 5 insertions(+), 3 deletions(-)

diff --git a/drivers/mmc/host/sdhci-msm.c b/drivers/mmc/host/sdhci-msm.c
index 32b1bcba47d6..31b1e83bf101 100644
--- a/drivers/mmc/host/sdhci-msm.c
+++ b/drivers/mmc/host/sdhci-msm.c
@@ -2925,12 +2925,14 @@ static void sdhci_msm_remove(struct platform_device *pdev)
 	struct sdhci_host *host = platform_get_drvdata(pdev);
 	struct sdhci_pltfm_host *pltfm_host = sdhci_priv(host);
 	struct sdhci_msm_host *msm_host = sdhci_pltfm_priv(pltfm_host);
-	int dead = (readl_relaxed(host->ioaddr + SDHCI_INT_STATUS) ==
-		    0xffffffff);
+	int dead, ret;
 
+	ret = pm_runtime_get_sync(&pdev->dev);
+
+	dead = ret < 0 ||
+	       readl_relaxed(host->ioaddr + SDHCI_INT_STATUS) == 0xffffffff;
 	sdhci_remove_host(host, dead);
 
-	pm_runtime_get_sync(&pdev->dev);
 	pm_runtime_disable(&pdev->dev);
 	pm_runtime_put_noidle(&pdev->dev);
 

---
base-commit: 18bc3012f24ca15c0650f707cbaf55e49d3d64f8
change-id: 20261215-sdhci-msm-remove-rpm-836716ec4e8c

Best regards,
--  
Alexandre Rapaille <arapaille@atlr-engineering.com>

