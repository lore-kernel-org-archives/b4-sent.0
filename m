From: Nizat Mikayilli <nacht@dxdmail.cc>
Date: Thu, 24 Dec 2026 22:26:14 +0100
Subject: [PATCH] arm64: dts: qcom: sm8550-samsung-gts9wifi: Reserve secure
 element GPIOs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-gts9wifi-reserve-gpios-v1-1-5e55770ec641@dxdmail.cc>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3MQQ5AMBBA0avIrE1iGlVcRSykRs2mpCNIxN01l
 n/x/gPKSVihLx5IfIrKFnNQWYBfpxgYZc4NpjINGVNjOLS7ZBFMnOnJGHbZFImsb5vZdWQdZLw
 nXuT+x8P4vh8UWle8aAAAAA==
X-Change-ID: 20261224-gts9wifi-reserve-gpios-115c86d79157
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 Nizat Mikayilli <nacht@dxdmail.cc>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798147575; l=1332;
 i=nacht@dxdmail.cc; s=20261004; h=from:subject:message-id;
 bh=+xzdR6P5cbUMnsnrurF+/yI8hRThruDgtt1jL8cQqz0=;
 b=loEgpv4DIN7QEUKKn/YdcVCNGfQMjDMczBBb9YlAfkf3rBWPOFcBp08Xov09CzOk2NYjvFw5Q
 JcOHqicXjyICwTD8YniBL1nCEhvtL+ElhGW5j1NAOuTX2YQGQcrYREa
X-Developer-Key: i=nacht@dxdmail.cc; a=ed25519;
 pk=Kay3P3pOJq5klUD+0/I8QX8JGOh0CeQXEwRVv7CMm4k=
X-Endpoint-Received: by B4 Relay for nacht@dxdmail.cc/20261004 with auth_id=1111
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

GPIOs 64 and 65 are the I2C bus of the secure element, and Samsung's
Android 17 device tree reserves them.

gpiolib reads the direction of every unreserved pin at boot, which can
crash the board if the firmware protects the pin. The tablet boots
without this change on the firmware tested so far (X710XXS5BYA5), so
this is a precaution for newer firmware.

Signed-off-by: Nizat Mikayilli <nacht@dxdmail.cc>
---
 arch/arm64/boot/dts/qcom/sm8550-samsung-gts9wifi.dts | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/arch/arm64/boot/dts/qcom/sm8550-samsung-gts9wifi.dts b/arch/arm64/boot/dts/qcom/sm8550-samsung-gts9wifi.dts
index 4416d481eb76..ee87f2926185 100644
--- a/arch/arm64/boot/dts/qcom/sm8550-samsung-gts9wifi.dts
+++ b/arch/arm64/boot/dts/qcom/sm8550-samsung-gts9wifi.dts
@@ -874,7 +874,8 @@ &sleep_clk {
 
 &tlmm {
 	/* GPIO36..39 (QUP1 SE2) are owned by TrustZone, likely for the fingerprint sensor. */
-	gpio-reserved-ranges = <36 4>;
+	/* GPIO64..65 (QUP2 SE2) are the I2C bus of the secure element. */
+	gpio-reserved-ranges = <36 4>, <64 2>;
 
 	bt_default: bt-default-state {
 		bt-en-pins {

---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261224-gts9wifi-reserve-gpios-115c86d79157

Best regards,
-- 
Nizat Mikayilli <nacht@dxdmail.cc>

