From: Edward Jessen <edwardjessen@gmail.com>
Date: Fri, 01 Jan 2027 13:25:43 -0600
Subject: [PATCH 1/2] dt-bindings: media: i2c: asahi-kasei,ak7375: Add
 AK7371
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-ak7371-vcm-v1-1-cbd2bfee7e70@gmail.com>
References: <20270101-ak7371-vcm-v1-0-cbd2bfee7e70@gmail.com>
In-Reply-To: <20270101-ak7371-vcm-v1-0-cbd2bfee7e70@gmail.com>
To: Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Tianshu Qiu <tian.shu.qiu@intel.com>
Cc: linux-media@vger.kernel.org, devicetree@vger.kernel.org, 
 Edward Jessen <edwardjessen@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798831542; l=803;
 i=edwardjessen@gmail.com; h=from:subject:message-id;
 bh=LRUwBok9ALxA9hLkdNvFcfwgUtN6P8IlcoO2eH+2OxY=;
 b=K4BCzeQgkP0R7Ig1TsM06kQk7j6QWh68A5AgPFJxKkXB/rxc4mJyponlTbg9YmWJrGfT6Q6sI
 dlq1GIts4TXCDMlho4D1AooGqI2t06Yp3qioGn/Sy+a2KpdbpXaXlJE
X-Developer-Key: i=edwardjessen@gmail.com; a=ed25519;
 pk=i/CaLjB/3M5LmIrYjEEcl4NadtmQXb5CS2fgn8A5PkQ=
X-Endpoint-Received: by B4 Relay for edwardjessen@gmail.com/default with auth_id=2081
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the Asahi Kasei AK7371 10-bit voice coil motor (VCM) lens actuator
compatible string to the ak7375 binding.

Signed-off-by: Edward Jessen <edwardjessen@gmail.com>
---
 Documentation/devicetree/bindings/media/i2c/asahi-kasei,ak7375.yaml | 1 +
 1 file changed, 1 insertion(+)

diff --git a/Documentation/devicetree/bindings/media/i2c/asahi-kasei,ak7375.yaml b/Documentation/devicetree/bindings/media/i2c/asahi-kasei,ak7375.yaml
index fe312cc6a873..6ee00b93739f 100644
--- a/Documentation/devicetree/bindings/media/i2c/asahi-kasei,ak7375.yaml
+++ b/Documentation/devicetree/bindings/media/i2c/asahi-kasei,ak7375.yaml
@@ -17,6 +17,7 @@ properties:
   compatible:
     enum:
       - asahi-kasei,ak7345
+      - asahi-kasei,ak7371
       - asahi-kasei,ak7375
 
   reg:

-- 
2.53.0

