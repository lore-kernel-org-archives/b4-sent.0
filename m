From: Suyuan Wang <shyckless@gmail.com>
Date: Tue, 15 Dec 2026 11:10:30 +0000
Subject: [PATCH v3 2/2] mmc: sdhci-msm: Disable clocks when runtime resume
 fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-sdhci-msm-v3-2-f29a635ae302@gmail.com>
References: <20261215-sdhci-msm-v3-0-f29a635ae302@gmail.com>
In-Reply-To: <20261215-sdhci-msm-v3-0-f29a635ae302@gmail.com>
To: ulfh@kernel.org, adrian.hunter@intel.com, 
 konrad.dybcio@oss.qualcomm.com
Cc: linux-kernel@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 linux-mmc@vger.kernel.org, andersson@kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797333029; l=4071;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=83vZq6MoS1p+d/aOaO8aTDOdXK9uLeIS0vIqGBwoiYA=;
 b=DYrsO74CI4shqyXKxsqpljHjDHEKqb0jYccC1FeOF+jSfF4D5y4icnCt7fyoCbNqkgYFcdPig
 Fpr+ERQ2DOnC2/0iBijKMAeZkp0xuMCBS0L8m0XbDz8B5jpBcJqsxGB
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

sdhci_msm_runtime_resume() enables the bulk clocks first. If restoring
the SDR DLL config or resuming the ICE fails after that, it returns the
error with the clocks still enabled. On the ICE error path the OPP
performance vote also stays in place.

The PM core then keeps the device in the suspended state, so
sdhci_msm_runtime_suspend() does not run and nothing disables the clocks
or drops the vote.

On both error paths, disable the clocks first and then drop the
performance vote, as sdhci_msm_runtime_suspend() does. On the DLL error
path the vote has not been taken again yet. The OPP core returns early
in that case, so dropping it there is harmless.

sdhci_msm_remove() resumes the device, accesses its registers and then
disables the bulk clocks. If that resume fails on one of these paths,
the clocks are now off at that point. Enable them again in this case, so
that the registers can be accessed and the clocks are disabled only
once.

If the clocks cannot be enabled there either, remove() still accesses
the registers, as it already does today when runtime resume fails to
enable the clocks. Handling that would need changes in the SDHCI and
CQHCI teardown, so this patch does not try to.

Found with a static analysis tool and checked by hand.

Fixes: 21f1e2d457ce ("mmc: sdhci-msm: Re-initialize DLL if MCLK is gated dynamically")
Fixes: c93767cf64eb ("mmc: sdhci-msm: add Inline Crypto Engine support")
Cc: stable@vger.kernel.org
Acked-by: Adrian Hunter <adrian.hunter@intel.com>
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
For stable backports, this patch needs commit 01f5ac9f01b3 ("mmc:
sdhci-msm: Resume runtime PM before accessing registers on remove").
---
 drivers/mmc/host/sdhci-msm.c | 27 ++++++++++++++++++++++-----
 1 file changed, 22 insertions(+), 5 deletions(-)

diff --git a/drivers/mmc/host/sdhci-msm.c b/drivers/mmc/host/sdhci-msm.c
index 399cc844ef5b..f270f265131b 100644
--- a/drivers/mmc/host/sdhci-msm.c
+++ b/drivers/mmc/host/sdhci-msm.c
@@ -2925,17 +2925,26 @@ static void sdhci_msm_remove(struct platform_device *pdev)
 	struct sdhci_host *host = platform_get_drvdata(pdev);
 	struct sdhci_pltfm_host *pltfm_host = sdhci_priv(host);
 	struct sdhci_msm_host *msm_host = sdhci_pltfm_priv(pltfm_host);
-	int dead;
+	int dead, ret = 0;
 
 	pm_runtime_get_sync(&pdev->dev);
 	pm_runtime_disable(&pdev->dev);
 	pm_runtime_put_noidle(&pdev->dev);
 
+	/* A failed resume leaves the clocks off, but the registers are used below */
+	if (pm_runtime_status_suspended(&pdev->dev)) {
+		ret = clk_bulk_prepare_enable(ARRAY_SIZE(msm_host->bulk_clks),
+					      msm_host->bulk_clks);
+		if (ret)
+			dev_err(&pdev->dev, "Failed to enable clocks: %d\n", ret);
+	}
+
 	dead = (readl_relaxed(host->ioaddr + SDHCI_INT_STATUS) == 0xffffffff);
 	sdhci_remove_host(host, dead);
 
-	clk_bulk_disable_unprepare(ARRAY_SIZE(msm_host->bulk_clks),
-				   msm_host->bulk_clks);
+	if (!ret)
+		clk_bulk_disable_unprepare(ARRAY_SIZE(msm_host->bulk_clks),
+					   msm_host->bulk_clks);
 	if (!IS_ERR(msm_host->bus_clk))
 		clk_disable_unprepare(msm_host->bus_clk);
 }
@@ -2978,19 +2987,27 @@ static int sdhci_msm_runtime_resume(struct device *dev)
 	if (msm_host->restore_dll_config && msm_host->clk_rate) {
 		ret = sdhci_msm_restore_sdr_dll_config(host);
 		if (ret)
-			return ret;
+			goto err_disable_clks;
 	}
 
 	dev_pm_opp_set_rate(dev, msm_host->clk_rate);
 
 	ret = sdhci_msm_ice_resume(msm_host);
 	if (ret)
-		return ret;
+		goto err_disable_clks;
 
 	spin_lock_irqsave(&host->lock, flags);
 	host->runtime_suspended = false;
 	spin_unlock_irqrestore(&host->lock, flags);
 
+	return ret;
+
+err_disable_clks:
+	clk_bulk_disable_unprepare(ARRAY_SIZE(msm_host->bulk_clks),
+				   msm_host->bulk_clks);
+	/* Drop the performance vote once the clocks are off */
+	dev_pm_opp_set_opp(dev, NULL);
+
 	return ret;
 }
 

-- 
2.34.1

