From: =?utf-8?q?Alexandru_Andrie=C8=99?= <alex.andries.aa@gmail.com>
Date: Sun, 29 Nov 2026 20:17:29 +0100
Subject: [PATCH 1/2] dt-bindings: arm: qcom: Document Xiaomi MIX 4 (odin)
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261129-upstream-sm8350-xiaomi-odin-v1-v1-1-4711c4fec4bd@gmail.com>
References: <20261129-upstream-sm8350-xiaomi-odin-v1-v1-0-4711c4fec4bd@gmail.com>
In-Reply-To: <20261129-upstream-sm8350-xiaomi-odin-v1-v1-0-4711c4fec4bd@gmail.com>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, 
 =?utf-8?q?Alexandru_Andrie=C8=99?= <alex.andries.aa@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795979865; l=788;
 i=alex.andries.aa@gmail.com; s=20261118; h=from:subject:message-id;
 bh=8V+z6jFk9b5JhFioWUT1w+NPQp9ksOoO5dfmu+ucuCg=;
 b=5FIM2LvoB4xGBLNQxwjERHHQArZYj+LQLOrghckQQ19/0ssrQc6tIXPd8mh9DwUJezBtMyRye
 6dm/5c5ctwZCIfFmHt+PMLrTdZJKkPDj/g0dvk5ITor1VkD64f5AESX
X-Developer-Key: i=alex.andries.aa@gmail.com; a=ed25519;
 pk=kNAqgavfB7uUd1mA8o8TszhGxzyqBwY71PGO/oK4v84=
X-Endpoint-Received: by B4 Relay for alex.andries.aa@gmail.com/20261118 with auth_id=1564
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the board compatible string for the Xiaomi MIX 4 smartphone,
powered by the Qualcomm Snapdragon 888+ (SM8350) SoC.

Signed-off-by: Alexandru Andrieș <alex.andries.aa@gmail.com>
---
 Documentation/devicetree/bindings/arm/qcom.yaml | 1 +
 1 file changed, 1 insertion(+)

diff --git a/Documentation/devicetree/bindings/arm/qcom.yaml b/Documentation/devicetree/bindings/arm/qcom.yaml
index 121ca557ce1e..74c90a40f7c3 100644
--- a/Documentation/devicetree/bindings/arm/qcom.yaml
+++ b/Documentation/devicetree/bindings/arm/qcom.yaml
@@ -1157,6 +1157,7 @@ properties:
               - qcom,sm8350-mtp
               - sony,pdx214-generic
               - sony,pdx215-generic
+              - xiaomi,odin
           - const: qcom,sm8350
 
       - items:

-- 
2.56.1

