From: Soheyb Boulaa <commits@soheyb.dev>
Date: Thu, 31 Dec 2026 15:52:26 +0100
Subject: [PATCH v4 1/3] phy: exynos5-usbdrd: power the Exynos2200 phy down
 when its init fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-phy-exynos2200-init-v4-1-c70b649173f1@soheyb.dev>
References: <20261231-phy-exynos2200-init-v4-0-c70b649173f1@soheyb.dev>
In-Reply-To: <20261231-phy-exynos2200-init-v4-0-c70b649173f1@soheyb.dev>
To: Vinod Koul <vkoul@kernel.org>, Krzysztof Kozlowski <krzk@kernel.org>
Cc: Neil Armstrong <neil.armstrong@linaro.org>, 
 Manivannan Sadhasivam <mani@kernel.org>, 
 Peter Griffin <peter.griffin@linaro.org>, 
 Alim Akhtar <alim.akhtar@samsung.com>, 
 Ivaylo Ivanov <ivo.ivanov.ivanov1@gmail.com>, linux-phy@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, linux-samsung-soc@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Soheyb Boulaa <commits@soheyb.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=1722; i=commits@soheyb.dev;
 h=from:subject:message-id; bh=yGgkf71zllybfI4+l77/8vqLCaZo8MbP283Oi2KJq+Y=;
 b=owGbwMvMwCVm2Sc2W/aqVjjjabUkhmyzHN2qpftzClezH9Y6bF4oeGuWwK1Pd0/NeMW7Ynamb
 VGo6MyWjlIWBjEuBlkxRRbVzkPyy9pYpzSFtMjAzGFlAhnCwMUpABMpNGT4n8R47KzlAvM25vxj
 xRN6Ts+dbbmlw+VwdKPF/x2n/s6wNWT4Z61+uHulm1mRcGmDl7eYk6jp9Z4v52Yk6R0z4S1/Kn+
 fGQA=
X-Developer-Key: i=commits@soheyb.dev; a=openpgp;
 fpr=2589C21FA68605948254841C398E169B1DD52A57
X-Endpoint-Received: by B4 Relay for commits@soheyb.dev/default with auth_id=2064
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

exynos2200_usbdrd_phy_init() enables the regulators of the UTMI phy and
takes the phy out of isolation in the PMU before it enables the clocks.
When clk_bulk_prepare_enable() fails, it returns without undoing
either. The phy core does not count a failed init, so no exit undoes
them later: the phy stays out of isolation, and its supplies stay
enabled, until an init and an exit succeed.

Isolate the phy again and disable the UTMI regulators when the clocks
fail to enable.

Fixes: cc52a697f87e ("phy: exynos5-usbdrd: support Exynos USBDRD 3.2 4nm controller")
Signed-off-by: Soheyb Boulaa <commits@soheyb.dev>
---
 drivers/phy/samsung/phy-exynos5-usbdrd.c | 10 +++++++++-
 1 file changed, 9 insertions(+), 1 deletion(-)

diff --git a/drivers/phy/samsung/phy-exynos5-usbdrd.c b/drivers/phy/samsung/phy-exynos5-usbdrd.c
index 2186b745d..647bf3fe1 100644
--- a/drivers/phy/samsung/phy-exynos5-usbdrd.c
+++ b/drivers/phy/samsung/phy-exynos5-usbdrd.c
@@ -1463,7 +1463,7 @@ static int exynos2200_usbdrd_phy_init(struct phy *phy)
 
 	ret = clk_bulk_prepare_enable(phy_drd->drv_data->n_clks, phy_drd->clks);
 	if (ret)
-		return ret;
+		goto power_down;
 
 	/* Set up the link controller */
 	exynos2200_usbdrd_link_init(phy_drd);
@@ -1477,6 +1477,14 @@ static int exynos2200_usbdrd_phy_init(struct phy *phy)
 	clk_bulk_disable_unprepare(phy_drd->drv_data->n_clks, phy_drd->clks);
 
 	return ret;
+
+power_down:
+	exynos5_usbdrd_phy_isol(inst, true);
+	if (inst->phy_cfg->id == EXYNOS5_DRDPHY_UTMI)
+		regulator_bulk_disable(phy_drd->drv_data->n_regulators,
+				       phy_drd->regulators);
+
+	return ret;
 }
 
 static int exynos2200_usbdrd_phy_exit(struct phy *phy)

-- 
2.56.1

