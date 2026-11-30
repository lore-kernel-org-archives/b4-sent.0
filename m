From: Robert Ijtsma <robertijtsma@gmail.com>
Date: Mon, 30 Nov 2026 21:10:35 +0100
Subject: [PATCH v3 3/4] media: dt-bindings: ovti,ov7251: allow
 clock-noncontinuous
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261130-ov7251-strobe-ncont-v3-3-cc706dd0e716@gmail.com>
References: <20261130-ov7251-strobe-ncont-v3-0-cc706dd0e716@gmail.com>
In-Reply-To: <20261130-ov7251-strobe-ncont-v3-0-cc706dd0e716@gmail.com>
To: Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Jacopo Mondi <jacopo@jmondi.org>, 
 Todor Tomov <todor.too@gmail.com>, Daniel Scally <djrscally@gmail.com>, 
 Andy Shevchenko <andriy.shevchenko@linux.intel.com>
Cc: Antoine Pichot <antoine.pichot@gmail.com>, 
 Dave Stevenson <dave.stevenson@raspberrypi.com>, 
 linux-media@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Robert Ijtsma <robertijtsma@gmail.com>, 
 Mauro Carvalho Chehab <mchehab+samsung@kernel.org>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796069435; l=924;
 i=robertijtsma@gmail.com; s=20261122; h=from:subject:message-id;
 bh=l4t+C6e2NPTpHs2Tz8CTX61drRN6Gogv5q16haOXzcA=;
 b=CGihJI2F0cj3SpFEHx+59/SA12bzsC3xIW/XqeW1Pb/ZSvTYelJdX69PBsDO/0gZZj1r0joTC
 UtrA5286DL0DCwyJeh0+0bFVTXJVAhEJlPOAYo6l3CLvuup52HdBROW
X-Developer-Key: i=robertijtsma@gmail.com; a=ed25519;
 pk=qiDyKVqFicxFIR5sB5m+p9SWPKL2/+mMoiQnUx0C9P0=
X-Endpoint-Received: by B4 Relay for robertijtsma@gmail.com/20261122 with auth_id=1604
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The OV7251 supports gating its MIPI CSI-2 clock lane in LP-11 during
blanking intervals, which is required by CSI-2 receivers such as
Qualcomm CAMSS on SC8180X.

Allow the standard clock-noncontinuous property on the sensor's CSI-2
endpoint.

Signed-off-by: Robert Ijtsma <robertijtsma@gmail.com>
---
 Documentation/devicetree/bindings/media/i2c/ovti,ov7251.yaml | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/Documentation/devicetree/bindings/media/i2c/ovti,ov7251.yaml b/Documentation/devicetree/bindings/media/i2c/ovti,ov7251.yaml
index 922996da59b2..8aee4c9799ae 100644
--- a/Documentation/devicetree/bindings/media/i2c/ovti,ov7251.yaml
+++ b/Documentation/devicetree/bindings/media/i2c/ovti,ov7251.yaml
@@ -60,6 +60,8 @@ properties:
           clock-lanes:
             maximum: 1
 
+          clock-noncontinuous: true
+
           data-lanes:
             maxItems: 1
 

-- 
2.56.0

