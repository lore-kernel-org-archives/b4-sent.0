From: YuChia-Kan <raspberrykan@stu.hqu.edu.cn>
Date: Mon, 28 Dec 2026 02:52:57 +0800
Subject: [PATCH] arm64: dts: amlogic: disable eth_phy_mux on Xiaomi Mi Box
 4
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261228-mibox4-disable-eth_phy_mux-v1-1-48e50cd9200a@stu.hqu.edu.cn>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMTQ6CMBAG0KuQWTuJFCXEqxhDOuXDjpGftGBqC
 He36vJt3kYRQRHpUmwU8NKo05hRHgpy3o53sHbZZI6mLo1peFCZ0ok7jVaeYCy+nf27HdbEsL2
 gqatKzo5yMAf0mn759fZ3XOUBt3xH2vcPBEnB0X4AAAA=
X-Change-ID: 20261228-mibox4-disable-eth_phy_mux-eafbe8633b5c
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Kevin Hilman <khilman@baylibre.com>, Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>
Cc: devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-amlogic@lists.infradead.org, YuChia-Kan <raspberrykan@stu.hqu.edu.cn>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1279;
 i=raspberrykan@stu.hqu.edu.cn; h=from:subject:message-id;
 bh=2JtZfOcIsOJ8aWstvyqXCqx6NoslOH5MWJU9yLm+sxQ=;
 b=owEBbQKS/ZANAwAKAZoNcluxItUHAcsmYgBrMV6L/igtZ3dwZpCCD0wO4nbPdeSY2pHXW6sU5
 gzH7FwjdyGJAjMEAAEKAB0WIQTDd02egjFwFlgfDD2aDXJbsSLVBwUCazFeiwAKCRCaDXJbsSLV
 B6CBD/0RyXUW8/d52jC0JGawxhoZN02AUH1pHVRSWYAH4LaIiTIV3YGB08PYpIrddC+3d8yqA2V
 OdduG7pGWdKWFtezGpudcRLXd3J117fpQIQtgbxcVdem2SNV5ca90khpfg2N93Bla3/uw18GoDN
 DApNDdfIdqpzV5/YelVfoyamhLmm+kwMQdUx2xq0yDWXZSpVgldzOZ2UtxRJIuiE1e+BnWmC0NH
 kpNEbm/9abI4kX90w4IuYwCgEB4LR4BWwU3E/xrrf6bDs7kcqPfTrF/pcgcwP6LMMrdaQ6HSOcn
 /6NFZmOKN4apxVNtW63kPUs88ceKebrgBIU7K6LEGYAATFFz5bjaPw7NuskRGqru+BtUH06Fo1Q
 Y4uDqzL4/XmHO2pb7AbkqLzXR9lLOE3KI/MczEUDGqTpiU36qtp2wCoN+Tdn0nVMZD7PDWQzLYT
 XZDg697BSw+7FDr2xsmNqa79kuFeQF/DVPgUi5rFpTelDSEimX3+UBWIBY37HhT/A7d6VlM2wbp
 /W1q2xAtKzcKAJofWBTuOrX/K1WqBeeWP7PQvTaM06jeMXIu1VEC0oy7OTfrsJoSFgkKXGpaE6k
 Yrp+RBMeQDTSLV/U2WBYetI+NEzkUzm+uyEUQDLUQs0sQfcgomkl85pkj3TLYrGw1Jc0NWECROM
 PT/2aFmOAsDIYMg==
X-Developer-Key: i=raspberrykan@stu.hqu.edu.cn; a=openpgp;
 fpr=C3774D9E82317016581F0C3D9A0D725BB122D507
X-Endpoint-Received: by B4 Relay for raspberrykan@stu.hqu.edu.cn/default with auth_id=2020
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Xiaomi Mi Box 4 does not have an onboard Ethernet port, so
the board DTS disables the Ethernet MAC.

However, the eth_phy_mux node inherited from the SoC DTSI
remains enabled, even though its parent MDIO bus is unavailable.

Disable eth_phy_mux as well to avoid leaving an unusable
device enabled in the device tree.

Fixes: 36f28822232a ("arm64: dts: amlogic: add Xiaomi Mi Box 4 support")
Signed-off-by: YuChia-Kan <raspberrykan@stu.hqu.edu.cn>
---
 arch/arm64/boot/dts/amlogic/meson-gxlx-s905l-xiaomi-mibox4.dts | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/arch/arm64/boot/dts/amlogic/meson-gxlx-s905l-xiaomi-mibox4.dts b/arch/arm64/boot/dts/amlogic/meson-gxlx-s905l-xiaomi-mibox4.dts
index 3b293dc31..f9a971cdd 100644
--- a/arch/arm64/boot/dts/amlogic/meson-gxlx-s905l-xiaomi-mibox4.dts
+++ b/arch/arm64/boot/dts/amlogic/meson-gxlx-s905l-xiaomi-mibox4.dts
@@ -232,6 +232,10 @@ &ethmac {
 	status = "disabled";
 };
 
+&eth_phy_mux {
+	status = "disabled";
+};
+
 &hdmi_tx {
 	status = "okay";
 	pinctrl-0 = <&hdmi_hpd_pins>, <&hdmi_i2c_pins>;

---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261228-mibox4-disable-eth_phy_mux-eafbe8633b5c

Best regards,
--  
YuChia-Kan <raspberrykan@stu.hqu.edu.cn>

