From: =?utf-8?q?Dawid_Wr=C3=B3bel?= <me@dawidwrobel.com>
Date: Thu, 10 Dec 2026 14:11:48 +0100
Subject: [PATCH] arm64: dts: qcom: sm8250-xiaomi-elish: add BT swctrl-gpios
 to qca6390 PMU
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261210-sm8250-xiaomi-elish-pmu-swctrl-v1-1-09645897922e@dawidwrobel.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/x3NXQqDMAwA4KuEPBto46a2V5E9OI0asCrNfgTx7
 oN9F/hONMkqhhFOzPJR023FCL4A7OdunYR0wAjIjivP3pGlhu+ODu22pCSL2kx7epN9+1deaCh
 vwYW6CU8usQDcs4x6/IP2cV0//fC9bnAAAAA=
X-Change-ID: 20261210-sm8250-xiaomi-elish-pmu-swctrl-d34909789b23
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Jianhua Lu <lujianhua000@gmail.com>, linux-arm-msm@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 =?utf-8?q?Dawid_Wr=C3=B3bel?= <me@dawidwrobel.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=982; i=me@dawidwrobel.com;
 h=from:subject:message-id; bh=smtawJfFkLsklh9ua2GfU5uQkUa2dqN1/cppiiopcNg=;
 b=owGbwMvMwCV2qrTGfeXVd28ZT6slMWRLLZXe+8/w99tT2UnJTiH/eTnjhUwk5t+X/jJ72gfLr
 9c/J70/3VHKwiDGxSArpsiilxa0xyr45fd3L36Hw8xhZQIZwsDFKQATObeR4Z9+yMJDhw7aMusr
 H4hal3Jwz8GkT29Pn//688h1lY+tCx4dZPhfKvnwwt7L1yq3+8lpXbfbXZl9YrGcw0lX75NHfQu
 /hLxgBAA=
X-Developer-Key: i=me@dawidwrobel.com; a=openpgp;
 fpr=B64A778E0E64049A70C831C8B7B81FA12B282A92
X-Endpoint-Received: by B4 Relay for me@dawidwrobel.com/default with auth_id=901
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the swctrl GPIO used by the qca6390 power management unit, following
the vendor device tree.

Signed-off-by: Dawid Wróbel <me@dawidwrobel.com>
---
 arch/arm64/boot/dts/qcom/sm8250-xiaomi-elish-common.dtsi | 1 +
 1 file changed, 1 insertion(+)

diff --git a/arch/arm64/boot/dts/qcom/sm8250-xiaomi-elish-common.dtsi b/arch/arm64/boot/dts/qcom/sm8250-xiaomi-elish-common.dtsi
index 945127dacc82..fdf95f0e7fa9 100644
--- a/arch/arm64/boot/dts/qcom/sm8250-xiaomi-elish-common.dtsi
+++ b/arch/arm64/boot/dts/qcom/sm8250-xiaomi-elish-common.dtsi
@@ -119,6 +119,7 @@ qca6390-pmu {
 
 		wlan-enable-gpios = <&tlmm 20 GPIO_ACTIVE_HIGH>;
 		bt-enable-gpios = <&tlmm 21 GPIO_ACTIVE_HIGH>;
+		swctrl-gpios = <&tlmm 124 GPIO_ACTIVE_HIGH>;
 
 		regulators {
 			vreg_pmu_rfa_cmn: ldo0 {

---
base-commit: 1745cacf888d9be5893e00692bbca6259cc46fca
change-id: 20261210-sm8250-xiaomi-elish-pmu-swctrl-d34909789b23

Best regards,
-- 
Dawid Wróbel <me@dawidwrobel.com>

