From: Vladlen Grachev <webholt@gmail.com>
Date: Sat, 26 Dec 2026 20:32:08 +0000
Subject: [PATCH 3/3] arm64: dts: qcom: msm8996-oneplus-common: Disable USB2
 LPM in gadget mode
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-op3t-boot-usb-v1-3-e1592444dcf2@gmail.com>
References: <20261226-op3t-boot-usb-v1-0-e1592444dcf2@gmail.com>
In-Reply-To: <20261226-op3t-boot-usb-v1-0-e1592444dcf2@gmail.com>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Martin Lillepuu <martin@mlp.ee>, 
 Vladlen Grachev <webholt@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798317136; l=1015;
 i=webholt@gmail.com; s=20261029; h=from:subject:message-id;
 bh=PjzbxAfpYnHUlkU3WhLYo0SqVdB0JjTQArh90o0AR3s=;
 b=aqVSDzI/evQhp7DlFRk6K6ivhyNNYqDlYNbVudcy8IaVVDvzX5spzD+mOimJtQwSiloRP7TZK
 SPzR/FIxdQcDLxXVeuG4BhDHsuIW8EB+ktJCReSFiUqW8r98BNLy7Qt
X-Developer-Key: i=webholt@gmail.com; a=ed25519;
 pk=8kq937AiLEx3pRQ9J+BUXm28cQqT4RyMTPY5dyb04kc=
X-Endpoint-Received: by B4 Relay for webholt@gmail.com/20261029 with auth_id=1356
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

With USB in peripheral mode, USB networking to the phone answers pings
after up to a second instead of a couple of milliseconds, which makes
ssh over USB almost unusable:

  before: rtt min/avg/max = 2.364/714.877/1052.416 ms
  after:  rtt min/avg/max = 2.242/2.347/2.569 ms

Disable USB2 Link Power Management in gadget mode, as
msm8996-xiaomi-common.dtsi already does.

Suggested-by: Martin Lillepuu <martin@mlp.ee>
Signed-off-by: Vladlen Grachev <webholt@gmail.com>
---
 arch/arm64/boot/dts/qcom/msm8996-oneplus-common.dtsi | 1 +
 1 file changed, 1 insertion(+)

diff --git a/arch/arm64/boot/dts/qcom/msm8996-oneplus-common.dtsi b/arch/arm64/boot/dts/qcom/msm8996-oneplus-common.dtsi
index d6613cce5a50..81da8c0de162 100644
--- a/arch/arm64/boot/dts/qcom/msm8996-oneplus-common.dtsi
+++ b/arch/arm64/boot/dts/qcom/msm8996-oneplus-common.dtsi
@@ -796,4 +796,5 @@ &usb3_dwc3 {
 	phy-names = "usb2-phy";
 
 	maximum-speed = "high-speed";
+	snps,usb2-gadget-lpm-disable;
 };

-- 
2.56.1

