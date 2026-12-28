From: Tom Fitzhenry <tom@tom-fitzhenry.me.uk>
Date: Tue, 29 Dec 2026 04:07:17 +1100
Subject: [PATCH] arm64: dts: rockchip: rk3588-quartzpro64: enable HDMI RX
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-rk3588-quartzpro64-hdmirx-v1-1-42772940c395@tom-fitzhenry.me.uk>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMyw6CQAyF4VchXdPEzuBk8FWICy5VKpFLBwyB8
 O6MmrP6FuffIbAKB7glOyh/JMjQR1CaQN2W/ZNRmmgwF+PIGI/a2av3OC2lztuog8uwbd6iK5I
 jl8XlliqI/1H5IeuvXdz/Dkv14nr+BuE4ToMslI59AAAA
X-Change-ID: 20261228-rk3588-quartzpro64-hdmirx-16164646931b
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Heiko Stuebner <heiko@sntech.de>
Cc: devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-rockchip@lists.infradead.org, Tom Fitzhenry <tom@tom-fitzhenry.me.uk>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openssh-sha256; t=1798477808; l=1484;
 i=tom@tom-fitzhenry.me.uk; h=from:subject:message-id;
 bh=BC0Mbs9pF/Y5iSOpZ00OnwUsoiA3ggD+q/GMrI2rQgM=;
 b=U1NIU0lHAAAAAQAAAEoAAAAac2stc3NoLWVkMjU1MTlAb3BlbnNzaC5jb20AAAAgDXehCuTKA
 LHgb0dV4iN0i0u2llSZLYgKMx+YPQY94aMAAAAEc3NoOgAAAAZwYXRhdHQAAAAAAAAABnNoYTUx
 MgAAAGcAAAAac2stc3NoLWVkMjU1MTlAb3BlbnNzaC5jb20AAABAw/Zm/GSbZ2lECaxNqyS3t4s
 p3TVwXwodIgxn5Ffgmorm3f5Pa1enEyJLwNEuz3wcQsj8g+XlEr65NUv0TMCSDQEAAPOJ
X-Developer-Key: i=tom@tom-fitzhenry.me.uk; a=openssh;
 fpr=SHA256:iW7ZhkItpYkdkVqq2vhEns5lEAcinyFe0f7Wyyt9NdA
X-Endpoint-Received: by B4 Relay for tom@tom-fitzhenry.me.uk/default with auth_id=2025
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Enable the HDMI RX controller, its CMA reserve pool, and the
HDMIIRX_DET_L HPD GPIO (GPIO2_B5) on the Pine64 QuartzPro64.

Signed-off-by: Tom Fitzhenry <tom@tom-fitzhenry.me.uk>
---
Reviewed and formatted with Gemini; tested on a Pine64 QuartzPro64.
---
 arch/arm64/boot/dts/rockchip/rk3588-quartzpro64.dts | 18 ++++++++++++++++++
 1 file changed, 18 insertions(+)

diff --git a/arch/arm64/boot/dts/rockchip/rk3588-quartzpro64.dts b/arch/arm64/boot/dts/rockchip/rk3588-quartzpro64.dts
index b2336c36da01..855f8f3fee72 100644
--- a/arch/arm64/boot/dts/rockchip/rk3588-quartzpro64.dts
+++ b/arch/arm64/boot/dts/rockchip/rk3588-quartzpro64.dts
@@ -291,6 +291,18 @@ &gpu {
 	status = "okay";
 };
 
+&hdmi_receiver {
+	hpd-gpios = <&gpio2 RK_PB5 GPIO_ACTIVE_LOW>;
+	pinctrl-names = "default";
+	pinctrl-0 = <&hdmim1_rx_cec &hdmim1_rx_hpdin &hdmim1_rx_scl
+		     &hdmim1_rx_sda &hdmirx_det>;
+	status = "okay";
+};
+
+&hdmi_receiver_cma {
+	status = "okay";
+};
+
 &i2c2 {
 	status = "okay";
 
@@ -352,6 +364,12 @@ &pd_gpu {
 };
 
 &pinctrl {
+	hdmirx {
+		hdmirx_det: hdmirx-det {
+			rockchip,pins = <2 RK_PB5 RK_FUNC_GPIO &pcfg_pull_none>;
+		};
+	};
+
 	hym8563 {
 		hym8563_int: hym8563-int {
 			rockchip,pins = <0 RK_PD4 RK_FUNC_GPIO &pcfg_pull_up>;

---
base-commit: 87b69755cfd30f028f8f8822a7f1ea88036f7d88
change-id: 20261228-rk3588-quartzpro64-hdmirx-16164646931b

Best regards,
--  
Tom Fitzhenry <tom@tom-fitzhenry.me.uk>

