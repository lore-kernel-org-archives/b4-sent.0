From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sat, 26 Dec 2026 11:50:06 +0000
Subject: [PATCH v5 4/5] phy: samsung-usb2: Allow internal links without
 VBUS
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-phy-samsung-usb2-exynos7420-hsic-v5-4-e116e4d745e1@gmail.com>
References: <20261226-phy-samsung-usb2-exynos7420-hsic-v5-0-e116e4d745e1@gmail.com>
In-Reply-To: <20261226-phy-samsung-usb2-exynos7420-hsic-v5-0-e116e4d745e1@gmail.com>
To: robh@kernel.org, krzk+dt@kernel.org, conor+dt@kernel.org, 
 vkoul@kernel.org, peter.griffin@linaro.org, s.nawrocki@samsung.com
Cc: m.szyprowski@samsung.com, linux-arm-kernel@lists.infradead.org, 
 neil.armstrong@linaro.org, linux-kernel@vger.kernel.org, 
 linux-samsung-soc@vger.kernel.org, devicetree@vger.kernel.org, 
 alim.akhtar@samsung.com, linux-phy@lists.infradead.org, mani@kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285802; l=3034;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=Q96llDBicxBvoF//4gzikLDWNNmX+etgPp2wV4W0H/0=;
 b=yFpxffXfxdI2y9TYvcXnvVpD5x9Gfg/geq7jvMdOWwtI7EjkCAT+a99EmeOtmETJndJl43Lnf
 DNaR3fFPo7jBB5DBlgf65Ap3jPpzm+ii6FDMPhD2a5QkRDfR+4nXvja
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

An internal HSIC link has no VBUS supply. Let the SoC configuration
skip acquiring a regulator for such a link. For external ports, use
devm_regulator_get_optional() so missing optional supplies stay NULL
while real errors such as -EPROBE_DEFER or -ENOMEM are propagated.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 Documentation/driver-api/phy/samsung-usb2.rst |  4 +++-
 drivers/phy/samsung/phy-samsung-usb2.c        | 15 +++++++++------
 drivers/phy/samsung/phy-samsung-usb2.h        |  1 +
 3 files changed, 13 insertions(+), 7 deletions(-)

diff --git a/Documentation/driver-api/phy/samsung-usb2.rst b/Documentation/driver-api/phy/samsung-usb2.rst
index 533aa44..fa18302 100644
--- a/Documentation/driver-api/phy/samsung-usb2.rst
+++ b/Documentation/driver-api/phy/samsung-usb2.rst
@@ -46,6 +46,7 @@ struct samsung_usb2_phy_config::
 	const struct samsung_usb2_common_phy *phys;
 	int (*rate_to_clk)(unsigned long, u32 *);
 	unsigned int num_phys;
+	bool no_vbus;
 	bool has_mode_switch;
   };
 
@@ -56,7 +57,8 @@ is non-zero, the driver verifies that the reference clock matches that
 rate on power-up before enabling clocks and invoking rate_to_clk().
 
 The num_phys is the number of phys handled by the driver. `*phys` is an
-array that contains the configuration for each phy. The has_mode_switch
+array that contains the configuration for each phy. Set no_vbus for
+internal links (such as HSIC) that have no VBUS supply. The has_mode_switch
 property is a boolean flag that determines whether the SoC has USB host
 and device on a single pair of pins. If so, a special register has to
 be modified to change the internal routing of these pins between a USB
diff --git a/drivers/phy/samsung/phy-samsung-usb2.c b/drivers/phy/samsung/phy-samsung-usb2.c
index f786d9b..2a24a53 100644
--- a/drivers/phy/samsung/phy-samsung-usb2.c
+++ b/drivers/phy/samsung/phy-samsung-usb2.c
@@ -389,12 +389,15 @@ static int samsung_usb2_phy_probe(struct platform_device *pdev)
 			return ret;
 	}
 
-	drv->vbus = devm_regulator_get(dev, "vbus");
-	if (IS_ERR(drv->vbus)) {
-		ret = PTR_ERR(drv->vbus);
-		if (ret == -EPROBE_DEFER)
-			return ret;
-		drv->vbus = NULL;
+	if (!cfg->no_vbus) {
+		drv->vbus = devm_regulator_get_optional(dev, "vbus");
+		if (IS_ERR(drv->vbus)) {
+			ret = PTR_ERR(drv->vbus);
+			if (ret != -ENODEV)
+				return dev_err_probe(dev, ret,
+						     "Failed to get vbus regulator\n");
+			drv->vbus = NULL;
+		}
 	}
 
 	for (i = 0; i < drv->cfg->num_phys; i++) {
diff --git a/drivers/phy/samsung/phy-samsung-usb2.h b/drivers/phy/samsung/phy-samsung-usb2.h
index 1cc0bdf..22086b9 100644
--- a/drivers/phy/samsung/phy-samsung-usb2.h
+++ b/drivers/phy/samsung/phy-samsung-usb2.h
@@ -71,6 +71,7 @@ struct samsung_usb2_phy_config {
 	const struct samsung_usb2_common_phy *phys;
 	int (*rate_to_clk)(unsigned long, u32 *);
 	unsigned int num_phys;
+	bool no_vbus;
 	bool has_mode_switch;
 	bool has_refclk_sel;
 };

-- 
2.98.0

