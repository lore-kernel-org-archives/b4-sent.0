From: Suyuan Wang <shyckless@gmail.com>
Date: Tue, 15 Dec 2026 11:10:29 +0000
Subject: [PATCH v3 1/2] mmc: sdhci-msm: Disable clocks before dropping the
 performance vote
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-sdhci-msm-v3-1-f29a635ae302@gmail.com>
References: <20261215-sdhci-msm-v3-0-f29a635ae302@gmail.com>
In-Reply-To: <20261215-sdhci-msm-v3-0-f29a635ae302@gmail.com>
To: ulfh@kernel.org, adrian.hunter@intel.com, 
 konrad.dybcio@oss.qualcomm.com
Cc: linux-kernel@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 linux-mmc@vger.kernel.org, andersson@kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797333029; l=1451;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=mECRrpE9+Cz0QbS+iJpvMleqv3IMswfaduHiNsHW+9k=;
 b=+XXq5YCzwDA3Nz+DdwPmjfHlpqcDfNOXt5B7+4yueXu8k6dIgiec3doiz7vityQR5D9upHMsv
 BYGJTPbX3/IDsv3LEAvTF+PGt5ccAXTs9yANFxjfFYih9N26MlGWEW4
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

sdhci_msm_runtime_suspend() calls dev_pm_opp_set_rate(dev, 0) and then
disables the bulk clocks. Despite its name, dev_pm_opp_set_rate() with a
rate of 0 does not touch the clock. It only drops the performance vote,
so the core clock keeps running without the vote until it is disabled.

Disable the clocks first and then drop the vote. Use
dev_pm_opp_set_opp(dev, NULL) for that, because it does the same and
makes clear that only the vote is dropped.

Suggested-by: Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
 drivers/mmc/host/sdhci-msm.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/drivers/mmc/host/sdhci-msm.c b/drivers/mmc/host/sdhci-msm.c
index d4957d41760b..399cc844ef5b 100644
--- a/drivers/mmc/host/sdhci-msm.c
+++ b/drivers/mmc/host/sdhci-msm.c
@@ -2951,10 +2951,10 @@ static int sdhci_msm_runtime_suspend(struct device *dev)
 	host->runtime_suspended = true;
 	spin_unlock_irqrestore(&host->lock, flags);
 
-	/* Drop the performance vote */
-	dev_pm_opp_set_rate(dev, 0);
 	clk_bulk_disable_unprepare(ARRAY_SIZE(msm_host->bulk_clks),
 				   msm_host->bulk_clks);
+	/* Drop the performance vote once the clocks are off */
+	dev_pm_opp_set_opp(dev, NULL);
 
 	return sdhci_msm_ice_suspend(msm_host);
 }

-- 
2.34.1

