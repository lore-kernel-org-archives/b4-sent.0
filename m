From: Mayank Raut <msingh2127@gmail.com>
Date: Tue, 22 Dec 2026 09:08:28 +0000
Subject: [PATCH v2] dt-bindings: iio: adc: amlogic,meson-saradc: Add
 Amlogic SC2
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261222-sc2-saradc-v2-1-4ed21f1f5039@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAs+KmsC/22OQQ6CMBBFr0K6dkw7IaCuvIdhMR2mUCNgWiQYw
 t2lsHX5Jv+/P4uKErxEdcsWFWTy0Q/9BnjKFLfUNwK+3lihxsIgGoiMEClQzeCslKIvV8bCqa3
 wDuL8vMse1cHxY5/CYzKkhKUoYAP13KZTctkceplHOAZMmWKtj+MQvvtTk0m6v/uTAQMuz5HEW
 taa7k1H/nXmoVPVuq4/xn4H090AAAA=
X-Change-ID: 20261221-sc2-saradc-fbe7e089c26f
In-Reply-To: <20261221-sc2-saradc-v1-1-f442aebbc00a@gmail.com>
References: <20261221-sc2-saradc-v1-1-f442aebbc00a@gmail.com>
To: Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Neil Armstrong <neil.armstrong@linaro.org>, 
 Kevin Hilman <khilman@baylibre.com>, Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 linux-iio@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-amlogic@lists.infradead.org, 
 linux-kernel@vger.kernel.org, Nick Xie <nick@khadas.com>, 
 Christian Marangi <ansuelsmth@gmail.com>, 
 Mauro Carvalho Chehab <mchehab+huawei@kernel.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797930511; l=2453;
 i=msingh2127@gmail.com; s=20261216; h=from:subject:message-id;
 bh=96IQK8RKa1tD1MH6N8LNvC1X4wiiJT/xf5T549v4GTU=;
 b=I47MznOXIia5ggEWL4q9QK2YWjVFNMxZ6ASIpussWEA3JriZ6LiU95C1MOJSthqmzuz2s/xG7
 +4zE4KLkHxfC15fWe88tzjBEMHJFaQouEKfchtuamn5SYwLHp+MowB/
X-Developer-Key: i=msingh2127@gmail.com; a=ed25519;
 pk=ovdfAebwOSneWpC4XMCc7d3WfD6+yQ/WxX4HXjHzoWc=
X-Endpoint-Received: by B4 Relay for msingh2127@gmail.com/20261216 with auth_id=1898
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The SAR ADC on the Amlogic SC2 (S905X4) has the same programming model
as on G12A and S4. Document amlogic,sc2-saradc with
amlogic,meson-g12a-saradc as the fallback, as for S4.

Signed-off-by: Mayank Raut <msingh2127@gmail.com>
---
Testing: Booted the combined SC2 series on next-20261217 on a Jio
JMSC200A. Unused clock and power domain shutdown were disabled.
The Jio JMSC200A leaves the SAR ADC disabled. ADC conversions were
not tested.

Tool use: Claude (Anthropic) and GPT (OpenAI) assisted with porting,
review, builds, hardware tests and drafting the submission.
---
Changes in v2:
- State that the programming model matches G12A and S4 instead of
  citing the vendor device tree, and drop the Link (Conor).
- Link to v1: https://lore.kernel.org/r/20261221-sc2-saradc-v1-1-f442aebbc00a@gmail.com

To: Jonathan Cameron <jic23@kernel.org>
To: David Lechner <dlechner@baylibre.com>
To: Nuno Sá <nuno.sa@analog.com>
To: Andy Shevchenko <andy@kernel.org>
To: Rob Herring <robh@kernel.org>
To: Krzysztof Kozlowski <krzk+dt@kernel.org>
To: Conor Dooley <conor+dt@kernel.org>
To: Neil Armstrong <neil.armstrong@linaro.org>
To: Kevin Hilman <khilman@baylibre.com>
To: Jerome Brunet <jbrunet@baylibre.com>
To: Martin Blumenstingl <martin.blumenstingl@googlemail.com>
Cc: linux-iio@vger.kernel.org
Cc: devicetree@vger.kernel.org
Cc: linux-arm-kernel@lists.infradead.org
Cc: linux-amlogic@lists.infradead.org
---
 Documentation/devicetree/bindings/iio/adc/amlogic,meson-saradc.yaml | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/Documentation/devicetree/bindings/iio/adc/amlogic,meson-saradc.yaml b/Documentation/devicetree/bindings/iio/adc/amlogic,meson-saradc.yaml
index 535213ba0c5e..863146a98155 100644
--- a/Documentation/devicetree/bindings/iio/adc/amlogic,meson-saradc.yaml
+++ b/Documentation/devicetree/bindings/iio/adc/amlogic,meson-saradc.yaml
@@ -30,7 +30,9 @@ properties:
           # Usage of this generic fallback is not allowed for new devices
           - const: amlogic,meson-saradc
       - items:
-          - const: amlogic,meson-s4-saradc
+          - enum:
+              - amlogic,meson-s4-saradc
+              - amlogic,sc2-saradc
           - const: amlogic,meson-g12a-saradc
 
   reg:

---
base-commit: 4ec6bc80cce1534fe02ad10f031a47952b7affa7
change-id: 20261221-sc2-saradc-fbe7e089c26f

Best regards,
--  
Mayank Raut <msingh2127@gmail.com>

