From: Long Zhao <longzhao@ambarella.com>
Date: Tue, 08 Dec 2026 17:18:25 +0800
Subject: [PATCH 1/2] dt-bindings: spi: add ambarella,cv75-spi
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-cv75-spi-v1-1-f445f8090c65@ambarella.com>
References: <20261208-cv75-spi-v1-0-f445f8090c65@ambarella.com>
In-Reply-To: <20261208-cv75-spi-v1-0-f445f8090c65@ambarella.com>
To: Mark Brown <broonie@kernel.org>, linux-spi@vger.kernel.org
Cc: Serge Semin <fancer.lancer@gmail.com>, Long Zhao <zl020895@163.com>, 
 linux-kernel@vger.kernel.org, Long Zhao <longzhao@ambarella.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, devicetree@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796721522; l=1111;
 i=longzhao@ambarella.com; s=20260730; h=from:subject:message-id;
 bh=/e0aU3g57m5TLGmZfq4bWMWCZcrQ+pO91g+hZSf4mgQ=;
 b=yJeAba1cIkIpanHGljFsyHfRMj4AYWgy4zIxuZ52Tp4uPbeI6nZVugGm7pihWdNatS9izpb/p
 Ek/8uOP2QNgBuPz85k0j2WPWWMG6YdmGX+eCb0yJHTvcl+2qCUpH6on
X-Developer-Key: i=longzhao@ambarella.com; a=ed25519;
 pk=/xGhPTOX0/eYsyTWzyjjgAIW1Z/YD+IlnOnvcdRozow=
X-Endpoint-Received: by B4 Relay for longzhao@ambarella.com/20260730 with auth_id=903
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the Ambarella CV75 compatible string to the Synopsys DW APB SSI
binding. The block is Ambarella IP with a DW-like register map, so it
is described as a DW APB SSI variant.

Signed-off-by: Long Zhao <longzhao@ambarella.com>

---
Cc: Rob Herring <robh@kernel.org>
Cc: Krzysztof Kozlowski <krzk+dt@kernel.org>
Cc: Conor Dooley <conor+dt@kernel.org>
Cc: devicetree@vger.kernel.org
---
 Documentation/devicetree/bindings/spi/snps,dw-apb-ssi.yaml | 1 +
 1 file changed, 1 insertion(+)

diff --git a/Documentation/devicetree/bindings/spi/snps,dw-apb-ssi.yaml b/Documentation/devicetree/bindings/spi/snps,dw-apb-ssi.yaml
index 95a5bd894e93..d4f4a7b9c8c9 100644
--- a/Documentation/devicetree/bindings/spi/snps,dw-apb-ssi.yaml
+++ b/Documentation/devicetree/bindings/spi/snps,dw-apb-ssi.yaml
@@ -48,6 +48,7 @@ properties:
       - description: Vendor controllers which use snps,dw-apb-ssi as fallback
         items:
           - enum:
+              - ambarella,cv75-spi
               - mscc,ocelot-spi
               - mscc,jaguar2-spi
               - sophgo,sg2042-spi

-- 
2.34.1

