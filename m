From: Long Zhao <longzhao@ambarella.com>
Date: Mon, 14 Dec 2026 16:11:24 +0800
Subject: [PATCH v3 1/3] dt-bindings: spi: add ambarella,cv75-spi
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-cv75-spi-v3-1-388f32ffb61e@ambarella.com>
References: <20261214-cv75-spi-v3-0-388f32ffb61e@ambarella.com>
In-Reply-To: <20261214-cv75-spi-v3-0-388f32ffb61e@ambarella.com>
To: Mark Brown <broonie@kernel.org>, linux-spi@vger.kernel.org
Cc: Serge Semin <fancer.lancer@gmail.com>, 
 Conor Dooley <conor+dt@kernel.org>, Long Zhao <zl020895@163.com>, 
 linux-kernel@vger.kernel.org, Long Zhao <longzhao@ambarella.com>, 
 Conor Dooley <conor.dooley@microchip.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, devicetree@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797235885; l=1347;
 i=longzhao@ambarella.com; s=20260730; h=from:subject:message-id;
 bh=2yY9StPDehfODXNbPmLY3h2WxpT0ewWGzdDXW8wczDU=;
 b=ExtoVHNfO7o4v1wzNU1518hP/jGyjmhipfkRlkOQ1kbwE6forrrrGjj5u+Xqpl3Nki66XW+FE
 vJeQW+aL7S3AdutKCHmtk3mvrKQuCCOKCCa4seuAnaUrOmHFcY0kjFi
X-Developer-Key: i=longzhao@ambarella.com; a=ed25519;
 pk=/xGhPTOX0/eYsyTWzyjjgAIW1Z/YD+IlnOnvcdRozow=
X-Endpoint-Received: by B4 Relay for longzhao@ambarella.com/20260730 with auth_id=903
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the Ambarella CV75 compatible string to the Synopsys DW APB SSI
binding, next to the other vendor variants.

ambarella,cv75-spi is standalone on purpose: a DT that binds only to
snps,dw-apb-ssi would run the generic dw_spi_pssi_init() path, which
cannot operate this IP. writing-bindings.rst forbids such a fallback.

Signed-off-by: Long Zhao <longzhao@ambarella.com>

---
Cc: Conor Dooley <conor.dooley@microchip.com>
Cc: Rob Herring <robh@kernel.org>
Cc: Krzysztof Kozlowski <krzk+dt@kernel.org>
Cc: devicetree@vger.kernel.org
---
 Documentation/devicetree/bindings/spi/snps,dw-apb-ssi.yaml | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/Documentation/devicetree/bindings/spi/snps,dw-apb-ssi.yaml b/Documentation/devicetree/bindings/spi/snps,dw-apb-ssi.yaml
index 41ec69f5dceb..005bc2f7d0e7 100644
--- a/Documentation/devicetree/bindings/spi/snps,dw-apb-ssi.yaml
+++ b/Documentation/devicetree/bindings/spi/snps,dw-apb-ssi.yaml
@@ -71,6 +71,8 @@ properties:
         const: microchip,sparx5-spi
       - description: Amazon Alpine SPI Controller
         const: amazon,alpine-dw-apb-ssi
+      - description: Ambarella CV75 SPI Controller
+        const: ambarella,cv75-spi
       - description: Vendor controllers which use snps,dw-apb-ssi as fallback
         items:
           - enum:

-- 
2.34.1

