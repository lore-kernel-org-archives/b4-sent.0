From: Peng Shun <pengshun2007@gmail.com>
Date: Sat, 19 Dec 2026 01:38:47 +0800
Subject: [PATCH 1/2] dt-bindings: can: flexcan: Document the SpacemiT K3
 controller
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-k3-flexcan-v1-1-420f5025a676@gmail.com>
References: <20261219-k3-flexcan-v1-0-420f5025a676@gmail.com>
In-Reply-To: <20261219-k3-flexcan-v1-0-420f5025a676@gmail.com>
To: Marc Kleine-Budde <mkl@pengutronix.de>, Yixun Lan <dlan@kernel.org>
Cc: Vincent Mailhol <mailhol@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Troy Mitchell <troy.mitchell@linux.spacemit.com>, 
 Paul Walmsley <pjw@kernel.org>, Palmer Dabbelt <palmer@dabbelt.com>, 
 Albert Ou <aou@eecs.berkeley.edu>, Alexandre Ghiti <alex@ghiti.fr>, 
 linux-can@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-riscv@lists.infradead.org, 
 spacemit@lists.linux.dev, Liu Changjie <liucj1228@outlook.com>, 
 Peng Shun <pengshun2007@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797615530; l=1026;
 i=pengshun2007@gmail.com; h=from:subject:message-id;
 bh=6CpGTU0FbAMBJSH4HTeAHW3sCyfhql469UVmCJKfqFQ=;
 b=6Tr6h3SnX5xqbRIRTrENKdEneTdJzq6L9ULYHD9rhQjnYv+v+V43QfuqSdqkPJYe8PVb8xbe3
 6nwck45LSf4BJCWTAYTgS0u0mUMCBVYctN6UoBzM11ZDFwDYYwPcS2p
X-Developer-Key: i=pengshun2007@gmail.com; a=ed25519;
 pk=PcxB1P611n3ND8UiPiuKGNas9VBq2nchxephyca3YYk=
X-Endpoint-Received: by B4 Relay for pengshun2007@gmail.com/default with auth_id=1927
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The application processor FlexCAN controllers on the SpacemiT K3
use the same register interface, two clocks and reset as the K1
controller. Add a K3 compatible with a K1 fallback so that the
existing K1 driver can bind to these controllers.

Signed-off-by: Peng Shun <pengshun2007@gmail.com>
---
 Documentation/devicetree/bindings/net/can/fsl,flexcan.yaml | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/Documentation/devicetree/bindings/net/can/fsl,flexcan.yaml b/Documentation/devicetree/bindings/net/can/fsl,flexcan.yaml
index eeb5272..f28caa5 100644
--- a/Documentation/devicetree/bindings/net/can/fsl,flexcan.yaml
+++ b/Documentation/devicetree/bindings/net/can/fsl,flexcan.yaml
@@ -27,6 +27,9 @@ properties:
           - fsl,lx2160ar1-flexcan
           - nxp,s32g2-flexcan
           - spacemit,k1-flexcan
+      - items:
+          - const: spacemit,k3-flexcan
+          - const: spacemit,k1-flexcan
       - items:
           - enum:
               - fsl,imx53-flexcan

-- 
2.56.1

