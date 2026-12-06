From: Robert Ijtsma <robertijtsma@gmail.com>
Date: Sun, 06 Dec 2026 20:30:41 +0100
Subject: [PATCH v4 1/3] dt-bindings: sram: document qcom,sc8180x-imem
 compatible
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-sc8180x-dts-ipa-v4-1-ec706490b5bc@gmail.com>
References: <20261206-sc8180x-dts-ipa-v4-0-ec706490b5bc@gmail.com>
In-Reply-To: <20261206-sc8180x-dts-ipa-v4-0-ec706490b5bc@gmail.com>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, 
 Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, 
 Abel Vesa <abelvesa@kernel.org>
Cc: Alex Elder <elder@kernel.org>, devicetree@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Robert Ijtsma <robertijtsma@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796585442; l=818;
 i=robertijtsma@gmail.com; s=20261122; h=from:subject:message-id;
 bh=3jnwYkwiw59tjzmjfU/Jr8Zjlc/rNlVli/RAqw571lQ=;
 b=gmqUo40Clp57krOB+ycbk/hM98FLH3js/fyINSry7z4C1QHZhevgSsYTG2hW8/jvkxBA1xsxT
 Nt8+M83XOCyDbKpyJ8E3797hoVVYOOyiEhU8qnP7LcImKsGoNdQKkwB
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
2.56.1

