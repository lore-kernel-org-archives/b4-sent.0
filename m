From: Vladlen Grachev <webholt@gmail.com>
Date: Sat, 26 Dec 2026 20:32:06 +0000
Subject: [PATCH 1/3] arm64: dts: qcom: msm8996-oneplus3t: Add qcom,msm-id
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-op3t-boot-usb-v1-1-e1592444dcf2@gmail.com>
References: <20261226-op3t-boot-usb-v1-0-e1592444dcf2@gmail.com>
In-Reply-To: <20261226-op3t-boot-usb-v1-0-e1592444dcf2@gmail.com>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Vladlen Grachev <webholt@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798317136; l=936;
 i=webholt@gmail.com; s=20261029; h=from:subject:message-id;
 bh=OtOocOALpQYElyNc9hrGiFFNTA86WCVh8r1A+O9flzI=;
 b=gTPRd4mtgvBkeru8jON/zOqSl1myQ3sbSuLjrJXZMpRMzE1xWmMSmZwtPe4WGPSuPtCQZ0TcG
 CQRQJL6QDvHBhvTbQGbDf7Txb5N0b7EuYkMjgqpR+HBetmenXjI2NuG
X-Developer-Key: i=webholt@gmail.com; a=ed25519;
 pk=8kq937AiLEx3pRQ9J+BUXm28cQqT4RyMTPY5dyb04kc=
X-Endpoint-Received: by B4 Relay for webholt@gmail.com/20261029 with auth_id=1356
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The stock bootloader (LK) of the OnePlus 3T picks the appended device tree
by qcom,msm-id and qcom,board-id. Without qcom,msm-id it refuses to boot
with "dtb not found".

The 3T has the MSM8996 Pro (MSM8996SG, id 305) v1.0; the vendor device
tree uses the same value.

Signed-off-by: Vladlen Grachev <webholt@gmail.com>
---
 arch/arm64/boot/dts/qcom/msm8996-oneplus3t.dts | 1 +
 1 file changed, 1 insertion(+)

diff --git a/arch/arm64/boot/dts/qcom/msm8996-oneplus3t.dts b/arch/arm64/boot/dts/qcom/msm8996-oneplus3t.dts
index 1d7b27c5aff6..7864fe9ded69 100644
--- a/arch/arm64/boot/dts/qcom/msm8996-oneplus3t.dts
+++ b/arch/arm64/boot/dts/qcom/msm8996-oneplus3t.dts
@@ -11,6 +11,7 @@ / {
 	model = "OnePlus 3T";
 	compatible = "oneplus,oneplus3t", "qcom,msm8996";
 	chassis-type = "handset";
+	qcom,msm-id = <305 0x10000>;
 	qcom,board-id = <8 0 15811 26>,
 			<8 0 15811 27>,
 			<8 0 15811 28>;

-- 
2.56.1

