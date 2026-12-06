From: Robert Ijtsma <robertijtsma@gmail.com>
Date: Sun, 06 Dec 2026 20:31:24 +0100
Subject: [PATCH v4 3/4] media: dt-bindings: ovti,ov7251: allow
 clock-noncontinuous
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-ov7251-strobe-ncont-v4-3-f4562c3cf5b5@gmail.com>
References: <20261206-ov7251-strobe-ncont-v4-0-f4562c3cf5b5@gmail.com>
In-Reply-To: <20261206-ov7251-strobe-ncont-v4-0-f4562c3cf5b5@gmail.com>
To: Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Jacopo Mondi <jacopo@jmondi.org>, 
 Todor Tomov <todor.too@gmail.com>, Daniel Scally <djrscally@gmail.com>, 
 Andy Shevchenko <andriy.shevchenko@linux.intel.com>
Cc: Antoine Pichot <antoine.pichot@gmail.com>, 
 Dave Stevenson <dave.stevenson@raspberrypi.com>, 
 linux-media@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Robert Ijtsma <robertijtsma@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796585483; l=924;
 i=robertijtsma@gmail.com; s=20261122; h=from:subject:message-id;
 bh=Egbt+hkqU6EiRo8FrwE9qi1KZMLk/CvwYGi+6uiXT94=;
 b=d/kx4symAj5Oj7IG6FYzooSfTitQPyR5doIV+tIDk0+0L8w5cBZx5zI0zmaWxg+ngIziebspi
 x1CWFRtZytcBmCWa4qwrJOtcU1kW3z3SnUMfIAeb+I/gn0KXpOnxndQ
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
2.56.1

