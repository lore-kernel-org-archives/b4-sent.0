From: Liu Yufei <lyf98405@gmail.com>
Date: Sat, 02 Jan 2027 10:06:32 +0800
Subject: [PATCH 1/4] dt-bindings: arm: hisilicon: Document Hi3516CV610 SoC
 and DEMB board
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-b4-hi3516cv610-soc-v1-1-266fddf12163@gmail.com>
References: <20270102-b4-hi3516cv610-soc-v1-0-266fddf12163@gmail.com>
In-Reply-To: <20270102-b4-hi3516cv610-soc-v1-0-266fddf12163@gmail.com>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Wei Xu <xuwei5@hisilicon.com>, 
 Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, 
 Philipp Zabel <p.zabel@pengutronix.de>
Cc: devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-clk@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 Liu Yufei <lyf98405@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798855591; l=921;
 i=lyf98405@gmail.com; s=20261028; h=from:subject:message-id;
 bh=idf5kZdoL3SalD9dCApReOQzZEnBCc+XykyyWPtLuAw=;
 b=jSNmTO7TmT0bZKktuCVWAqXv4C51/i0oziGzKYRgphY5ZTYqIRqI++ZWePeHSmJTCqE2gmnDY
 l9cf0Q3H/tmCVsVMBEIpgJ0fGXB36QGbC2GpHRJheQoVGILai1pSplV
X-Developer-Key: i=lyf98405@gmail.com; a=ed25519;
 pk=lc+pS6pGKgsSIrWd9Plh5gs4dnZRQT6qkyv+hvAy7hs=
X-Endpoint-Received: by B4 Relay for lyf98405@gmail.com/20261028 with auth_id=1873
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Document the HiSilicon Hi3516CV610 SoC and Hi3516CV610 DEMB evaluation
board compatibles.

Signed-off-by: Liu Yufei <lyf98405@gmail.com>
---
 Documentation/devicetree/bindings/arm/hisilicon/hisilicon.yaml | 5 +++++
 1 file changed, 5 insertions(+)

diff --git a/Documentation/devicetree/bindings/arm/hisilicon/hisilicon.yaml b/Documentation/devicetree/bindings/arm/hisilicon/hisilicon.yaml
index 540876322..d1c7e236d 100644
--- a/Documentation/devicetree/bindings/arm/hisilicon/hisilicon.yaml
+++ b/Documentation/devicetree/bindings/arm/hisilicon/hisilicon.yaml
@@ -15,6 +15,11 @@ properties:
 
   compatible:
     oneOf:
+      - description: Hi3516CV610 based boards.
+        items:
+          - const: hisilicon,hi3516cv610-demb
+          - const: hisilicon,hi3516cv610
+
       - description: Hi3660 based boards.
         items:
           - const: hisilicon,hi3660-hikey960

-- 
2.53.0

