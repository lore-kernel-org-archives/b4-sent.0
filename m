From: Soheyb Boulaa <commits@soheyb.dev>
Date: Thu, 31 Dec 2026 15:52:27 +0100
Subject: [PATCH v4 2/3] phy: exynos5-usbdrd: return the Exynos2200
 high-speed phy init error
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-phy-exynos2200-init-v4-2-c70b649173f1@soheyb.dev>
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
 Sashiko <sashiko-bot@kernel.org>, 
 Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=2093; i=commits@soheyb.dev;
 h=from:subject:message-id; bh=evd97yGNhrBLndep+Nhfu2KHblhwavVED9osb5AYeC4=;
 b=owGbwMvMwCVm2Sc2W/aqVjjjabUkhmyzHN1rundFvZl7rZ5NKOhMPMPCZnpsUugB1d4TqgtlT
 Kv980w7SlkYxLgYZMUUWVQ7D8kva2Od0hTSIgMzh5UJZAgDF6cATORCEMN/V7MYB92eG3diN7N+
 m+pw/6vSCeN4j89zPynudn/IcMHnAMMv5t0MN/+uyOD6NDest33WLjnRabLsgWnsciLZQjc5dyp
 zAQA=
X-Developer-Key: i=commits@soheyb.dev; a=openpgp;
 fpr=2589C21FA68605948254841C398E169B1DD52A57
X-Endpoint-Received: by B4 Relay for commits@soheyb.dev/default with auth_id=2064
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

exynos2200_usbdrd_utmi_init() ignores the result of phy_init() on the
high-speed phy and returns 0. When the high-speed phy fails to
initialize, the UTMI phy thus counts as initialized, and the controller
goes on with a high-speed phy that is not set up.

Return the result of phy_init(), so that a failed init of the
high-speed phy fails the init of the UTMI phy, and power the UTMI phy
down in that case, as when the clocks fail to enable. The clocks go off
on both paths, so the result is checked after they are disabled.

The next patch, which exits the high-speed phy with the UTMI phy, relies
on the result: an exit after a failed init would otherwise take the init
count of the high-speed phy below zero.

Fixes: cc52a697f87e ("phy: exynos5-usbdrd: support Exynos USBDRD 3.2 4nm controller")
Reported-by: Sashiko <sashiko-bot@kernel.org>
Closes: https://lore.kernel.org/linux-phy/sashiko-outbox-205724@kernel.org/
Signed-off-by: Soheyb Boulaa <commits@soheyb.dev>
Reviewed-by: Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
---
 drivers/phy/samsung/phy-exynos5-usbdrd.c | 9 +++++----
 1 file changed, 5 insertions(+), 4 deletions(-)

diff --git a/drivers/phy/samsung/phy-exynos5-usbdrd.c b/drivers/phy/samsung/phy-exynos5-usbdrd.c
index 647bf3fe1..2efe21811 100644
--- a/drivers/phy/samsung/phy-exynos5-usbdrd.c
+++ b/drivers/phy/samsung/phy-exynos5-usbdrd.c
@@ -1370,9 +1370,7 @@ static const struct phy_ops exynos7870_usbdrd_phy_ops = {
 static int exynos2200_usbdrd_utmi_init(struct exynos5_usbdrd_phy *phy_drd)
 {
 	/* Configure non-Samsung IP PHY, responsible for UTMI */
-	phy_init(phy_drd->hs_phy);
-
-	return 0;
+	return phy_init(phy_drd->hs_phy);
 }
 
 static void exynos2200_usbdrd_link_init(struct exynos5_usbdrd_phy *phy_drd)
@@ -1476,7 +1474,10 @@ static int exynos2200_usbdrd_phy_init(struct phy *phy)
 
 	clk_bulk_disable_unprepare(phy_drd->drv_data->n_clks, phy_drd->clks);
 
-	return ret;
+	if (ret)
+		goto power_down;
+
+	return 0;
 
 power_down:
 	exynos5_usbdrd_phy_isol(inst, true);

-- 
2.56.1

