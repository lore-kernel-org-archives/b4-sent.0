From: Robert Ijtsma <robertijtsma@gmail.com>
Date: Mon, 30 Nov 2026 21:11:16 +0100
Subject: [PATCH v3 1/2] dt-bindings: sram: document qcom,sc8180x-imem
 compatible
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261130-sc8180x-dts-ipa-v3-1-141ff9b0d2ef@gmail.com>
References: <20261130-sc8180x-dts-ipa-v3-0-141ff9b0d2ef@gmail.com>
In-Reply-To: <20261130-sc8180x-dts-ipa-v3-0-141ff9b0d2ef@gmail.com>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, 
 Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, 
 Abel Vesa <abelvesa@kernel.org>
Cc: devicetree@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Robert Ijtsma <robertijtsma@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796069477; l=818;
 i=robertijtsma@gmail.com; s=20261122; h=from:subject:message-id;
 bh=jnoBU4a+5q0gZ3bxPtxDuYhclBkThPmMIJkC3N2Qjz4=;
 b=owZ3nQFYvUlqj5fP8sC8DHg/GZDgrkT0OER0c5BCUd4ZD+PTNoqvIhLEFtfoQ07w8PK4pTV7o
 On38fqnHVL2C6E/UersFB1n7FSsY5oOg8VgAqaKBD8dqai8jbuO6Odi
X-Developer-Key: i=robertijtsma@gmail.com; a=ed25519;
 pk=qiDyKVqFicxFIR5sB5m+p9SWPKL2/+mMoiQnUx0C9P0=
X-Endpoint-Received: by B4 Relay for robertijtsma@gmail.com/20261122 with auth_id=1604
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Document the compatible string for the on-chip SRAM (IMEM) region on
Qualcomm SC8180X SoCs under the generic mmio-sram binding.

Signed-off-by: Robert Ijtsma <robertijtsma@gmail.com>
---
 Documentation/devicetree/bindings/sram/sram.yaml | 1 +
 1 file changed, 1 insertion(+)

diff --git a/Documentation/devicetree/bindings/sram/sram.yaml b/Documentation/devicetree/bindings/sram/sram.yaml
index 6ee0b1464722..a6353abcc17f 100644
--- a/Documentation/devicetree/bindings/sram/sram.yaml
+++ b/Documentation/devicetree/bindings/sram/sram.yaml
@@ -42,6 +42,7 @@ properties:
         - qcom,maili-imem
         - qcom,milos-imem
         - qcom,rpm-msg-ram
+        - qcom,sc8180x-imem
         - qcom,shikra-imem
         - rockchip,rk3288-pmu-sram
         - samsung,exynos850-acpm-sram

-- 
2.56.0

