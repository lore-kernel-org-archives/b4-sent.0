From: Soheyb Boulaa <commits@soheyb.dev>
Date: Thu, 31 Dec 2026 15:52:28 +0100
Subject: [PATCH v4 3/3] phy: exynos5-usbdrd: fix HS phy init count
 imbalance on Exynos2200
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-phy-exynos2200-init-v4-3-c70b649173f1@soheyb.dev>
References: <20261231-phy-exynos2200-init-v4-0-c70b649173f1@soheyb.dev>
In-Reply-To: <20261231-phy-exynos2200-init-v4-0-c70b649173f1@soheyb.dev>
To: Vinod Koul <vkoul@kernel.org>, Krzysztof Kozlowski <krzk@kernel.org>
Cc: Neil Armstrong <neil.armstrong@linaro.org>, 
 Manivannan Sadhasivam <mani@kernel.org>, 
 Peter Griffin <peter.griffin@linaro.org>, 
 Alim Akhtar <alim.akhtar@samsung.com>, 
 Ivaylo Ivanov <ivo.ivanov.ivanov1@gmail.com>, linux-phy@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, linux-samsung-soc@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Soheyb Boulaa <commits@soheyb.dev>, 
 stable@vger.kernel.org, 
 Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=1981; i=commits@soheyb.dev;
 h=from:subject:message-id; bh=lS7tTMA5l+vG+0gQK3b6JTvdepX/8T23OyByA3H87ko=;
 b=owGbwMvMwCVm2Sc2W/aqVjjjabUkhmyzHN1QmbYHkRuXrkrZO1Us5g3D2SsfZRgUivW2lRcsv
 r7s397NHaUsDGJcDLJiiiyqnYfkl7WxTmkKaZGBmcPKBDKEgYtTAC6ykOGvbClT/3Ru0cVTdrYW
 /9TdHnUtvm0vx+6tjQxP+nZKrXpnzvA/+FfF5BhJjomdiV+ur5q0zn33s2+7NB6euaZfcmOJh4o
 LAwA=
X-Developer-Key: i=commits@soheyb.dev; a=openpgp;
 fpr=2589C21FA68605948254841C398E169B1DD52A57
X-Endpoint-Received: by B4 Relay for commits@soheyb.dev/default with auth_id=2064
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

exynos2200_usbdrd_utmi_init() calls phy_init() on the high-speed phy,
but exynos2200_usbdrd_phy_exit() never calls phy_exit() on it. The init
count of the high-speed phy therefore never drops back to zero: after
the first init, every later phy_init() of it returns early, and its
clocks and supplies stay enabled across an exit of the UTMI phy.

When the high-speed phy loses power while the controller is suspended,
it is thus not set up again on resume, and the DWC3 core soft reset
times out:

  dwc3 11210000.usb: DWC3 controller soft reset failed

Exit the high-speed phy when the UTMI phy exits, last, once the rest of
the exit has succeeded: the phy core counts a failed exit as no exit,
so the high-speed phy has to stay initialized along with the UTMI phy.

Fixes: cc52a697f87e ("phy: exynos5-usbdrd: support Exynos USBDRD 3.2 4nm controller")
Cc: stable@vger.kernel.org
Signed-off-by: Soheyb Boulaa <commits@soheyb.dev>
Reviewed-by: Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
---
 drivers/phy/samsung/phy-exynos5-usbdrd.c | 11 +++++++++--
 1 file changed, 9 insertions(+), 2 deletions(-)

diff --git a/drivers/phy/samsung/phy-exynos5-usbdrd.c b/drivers/phy/samsung/phy-exynos5-usbdrd.c
index 2efe21811..92afba85f 100644
--- a/drivers/phy/samsung/phy-exynos5-usbdrd.c
+++ b/drivers/phy/samsung/phy-exynos5-usbdrd.c
@@ -1511,8 +1511,15 @@ static int exynos2200_usbdrd_phy_exit(struct phy *phy)
 	clk_bulk_disable_unprepare(phy_drd->drv_data->n_clks, phy_drd->clks);
 
 	exynos5_usbdrd_phy_isol(inst, true);
-	return regulator_bulk_disable(phy_drd->drv_data->n_regulators,
-				      phy_drd->regulators);
+	ret = regulator_bulk_disable(phy_drd->drv_data->n_regulators,
+				     phy_drd->regulators);
+	if (ret)
+		return ret;
+
+	if (inst->phy_cfg->id == EXYNOS5_DRDPHY_UTMI)
+		return phy_exit(phy_drd->hs_phy);
+
+	return 0;
 }
 
 static const struct phy_ops exynos2200_usbdrd_phy_ops = {

-- 
2.56.1

