From: Erik Peterson <emcp@enser.io>
Date: Tue, 22 Dec 2026 23:42:59 +0000
Subject: [PATCH v3 4/4] ARM: dts: qcom: msm8974-hammerhead: Keep the Wi-Fi
 card powered in suspend
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-b4-hammerhead-imu-mount-matrix-v3-4-46aa9bf73c9d@enser.io>
References: <20261222-b4-hammerhead-imu-mount-matrix-v3-0-46aa9bf73c9d@enser.io>
In-Reply-To: <20261222-b4-hammerhead-imu-mount-matrix-v3-0-46aa9bf73c9d@enser.io>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>
Cc: Abel Vesa <abelvesa@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Brian Masney <masneyb@onstation.org>, 
 Luca Weiss <luca@lucaweiss.eu>, linux-arm-msm@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Erik Peterson <emcp@enser.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797982979; l=1086;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=Xk+Cw4kzvKvbCoTNmwtWevaJCllaa8/gfkKgD5QcAYA=;
 b=fcBit6YSue3KICfm4AT1ZjIYm+p60wwCZXn2QR7D3Iem63Bm2VaRz42VBdMlzFJng+u2gx4Ji
 WYSil6ayvaxDmy7XhA2D9oUfoEF3IUgYIq5AwNYEX/tnInbuBR5HryP
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Wi-Fi does not survive system suspend. brcmfmac asks the MMC host to keep
the card powered, but the host does not advertise that it can, so the
card loses power and every access after resume fails until a reboot:

  brcmfmac: brcmf_ops_sdio_suspend: Failed to set pm_flags 1
  brcmfmac: brcmf_sdio_bus_sleep: error while changing bus sleep state -110

Add keep-power-in-suspend.

Signed-off-by: Erik Peterson <emcp@enser.io>
---
 arch/arm/boot/dts/qcom/qcom-msm8974-lge-nexus5-hammerhead.dts | 1 +
 1 file changed, 1 insertion(+)

diff --git a/arch/arm/boot/dts/qcom/qcom-msm8974-lge-nexus5-hammerhead.dts b/arch/arm/boot/dts/qcom/qcom-msm8974-lge-nexus5-hammerhead.dts
index 06f26b604225..babbadf420a7 100644
--- a/arch/arm/boot/dts/qcom/qcom-msm8974-lge-nexus5-hammerhead.dts
+++ b/arch/arm/boot/dts/qcom/qcom-msm8974-lge-nexus5-hammerhead.dts
@@ -584,6 +584,7 @@ &sdhc_2 {
 	vmmc-supply = <&vreg_wlan>;
 	vqmmc-supply = <&pm8941_s3>;
 	non-removable;
+	keep-power-in-suspend;
 
 	pinctrl-names = "default", "sleep";
 	pinctrl-0 = <&sdc2_on>;

-- 
2.56.1

