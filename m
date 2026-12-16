From: Devon Openheim <devopenm@proton.me>
Date: Wed, 16 Dec 2026 14:31:27 +0100
Subject: [PATCH v4 2/3] arm64: dts: qcom: msm8937: add usb-role-switch to
 usb
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-b4-montana-dts-v4-2-b2dfef9bcbf0@proton.me>
References: <20261216-b4-montana-dts-v4-0-b2dfef9bcbf0@proton.me>
In-Reply-To: <20261216-b4-montana-dts-v4-0-b2dfef9bcbf0@proton.me>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Abel Vesa <abelvesa@kernel.org>, linux-arm-msm@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797427894; l=780;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=16J/Krhn5dXD/VCZ3UaKgyoDl79JryF32pWmsKmNUUE=;
 b=oEYpU8hoQsxUtqndW2/ocky9QAfOI/JZiizOZDGUwf4NoasTHih268+UwYn38p/SYIyxqC6P1
 Yk9f2gMXJUiCjIp1K7X44Hwnm38v0blcm/kv0B/IOUrZ+dZpes4ZStt
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add usb-role-switch to the USB controller node in msm8937.dtsi so that
boards using OF graph connector bindings can reference it without
duplicating the SoC capability property in board devicetrees.

Signed-off-by: Devon Openheim <devopenm@proton.me>
---
 arch/arm64/boot/dts/qcom/msm8937.dtsi | 1 +
 1 file changed, 1 insertion(+)

diff --git a/arch/arm64/boot/dts/qcom/msm8937.dtsi b/arch/arm64/boot/dts/qcom/msm8937.dtsi
index 7de6447de..eb73e3c67 100644
--- a/arch/arm64/boot/dts/qcom/msm8937.dtsi
+++ b/arch/arm64/boot/dts/qcom/msm8937.dtsi
@@ -1684,6 +1684,7 @@ usb: usb@78db000 {
 			ahb-burst-config = <0>;
 			phy-names = "usb-phy";
 			phys = <&usb_hs_phy>;
+			usb-role-switch;
 			status = "disabled";
 			#reset-cells = <1>;
 		};

-- 
2.56.1

