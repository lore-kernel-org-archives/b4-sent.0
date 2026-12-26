From: Bin Kong <0x200kb@gmail.com>
Date: Sun, 27 Dec 2026 02:30:00 +0800
Subject: [PATCH v2 1/2] soc: qcom: spm: Remove bogus DIV_ROUND_UP() with
 zero uV_step
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-lumia-07-qcom-spm-fixes-v2-1-777c60a4705f@gmail.com>
References: <20261227-lumia-07-qcom-spm-fixes-v2-0-777c60a4705f@gmail.com>
In-Reply-To: <20261227-lumia-07-qcom-spm-fixes-v2-0-777c60a4705f@gmail.com>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>
Cc: linux-kernel@vger.kernel.org, Abel Vesa <abelvesa@kernel.org>, 
 linux-arm-msm@vger.kernel.org, stable@vger.kernel.org, 
 Bin Kong <0x200kb@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798309801; l=1332;
 i=0x200kb@gmail.com; s=lumia-b4; h=from:subject:message-id;
 bh=21jm3NZAno1rTUZtA1kSj8tT6uLYCAuh6yMnog9YqOc=;
 b=FO4R30QgQzrDECXLPyYFlF4Af46Uf873AG10JnNb/QYRQo4pNFopDVmcQeJAypGrScXSSIwQ/
 KOCon9ykyfdCLSPbfp69FJOUGAjcj+FQRwtwADxaOzuOC8qbBYxGZA9
X-Developer-Key: i=0x200kb@gmail.com; a=ed25519;
 pk=JxrXstI7t0Ch0PtgQy9T7B6frkqCxfLPD8H4RK9kxxU=
X-Endpoint-Received: by B4 Relay for 0x200kb@gmail.com/lumia-b4 with auth_id=1779
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

spm_register_regulator() describes its voltage table via
rdesc->linear_ranges and leaves rdesc->min_uV and rdesc->uV_step at 0.
Executing DIV_ROUND_UP(drv->reg_data->init_uV - rdesc->min_uV,
rdesc->uV_step) immediately triggers a division-by-zero before the next
statement overwrites drv->volt_sel using
linear_range_get_selector_high().

Drop the stale DIV_ROUND_UP() calculation.

Tested on Nokia Lumia 1020 (MSM8960 SAW2 v1.1 CPU regulator bring-up).

Fixes: 6496dba142f4 ("soc: qcom: spm: add support for voltage regulator")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Kong <0x200kb@gmail.com>
---
 drivers/soc/qcom/spm.c | 2 --
 1 file changed, 2 deletions(-)

diff --git a/drivers/soc/qcom/spm.c b/drivers/soc/qcom/spm.c
index 9da52c255..8247ccc33 100644
--- a/drivers/soc/qcom/spm.c
+++ b/drivers/soc/qcom/spm.c
@@ -451,8 +451,6 @@ static int spm_register_regulator(struct device *dev, struct spm_driver_data *dr
 	 * Program initial voltage, otherwise registration will also try
 	 * setting the voltage, which might result in undervolting the CPU.
 	 */
-	drv->volt_sel = DIV_ROUND_UP(drv->reg_data->init_uV - rdesc->min_uV,
-				     rdesc->uV_step);
 	ret = linear_range_get_selector_high(drv->reg_data->range,
 					     drv->reg_data->init_uV,
 					     &drv->volt_sel,

-- 
2.52.1

