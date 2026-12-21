From: Mayank Raut <msingh2127@gmail.com>
Date: Mon, 21 Dec 2026 11:56:57 +0000
Subject: [PATCH] dt-bindings: iio: adc: amlogic,meson-saradc: Add Amlogic
 SC2
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-sc2-saradc-v1-1-f442aebbc00a@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAgUKWsC/yWNQQ6DMAwEv4J8riViVVD6laqH2DglHNIqhgoJ8
 fcm5Tir3dkdTHNUg3uzQ9ZvtPhOBdylAZl8einGsTBQS50jcmhCaD77UTCw9treBqEuQBl8soa
 4/WWP58m28qyyVENtsDdFzj7JVKPq4ism3RY8D1wPx/ED7TjS5ZUAAAA=
X-Change-ID: 20261221-sc2-saradc-fbe7e089c26f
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
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797854218; l=2032;
 i=msingh2127@gmail.com; s=20261216; h=from:subject:message-id;
 bh=Yvavo6V7ZS7UV6j0Pg3kYnhXkbRoZ8fVNXnEg7jEL9Y=;
 b=0nHCxsSw6gCN1kzxNcm0/FjTQ2QY6EI+YFH53lXPUsMfoaz2LGFpxHy8ag4AdOQc3VYZXFeNY
 15iw3/CzzZdAPwMNeJprWfcyEy0sDo3wZchfRhKmpr0L2pqNsxu9FkK
X-Developer-Key: i=msingh2127@gmail.com; a=ed25519;
 pk=ovdfAebwOSneWpC4XMCc7d3WfD6+yQ/WxX4HXjHzoWc=
X-Endpoint-Received: by B4 Relay for msingh2127@gmail.com/20261216 with auth_id=1898
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Amlogic's SC2 (S905X4) device tree identifies the SAR ADC as a G12A
controller and supplies the same four clocks. Document amlogic,sc2-saradc
with amlogic,meson-g12a-saradc as the fallback, as on S4.

Link: https://nest-open-source.googlesource.com/manifest_repos/kernel/+/3826944a9160b6e9b8cc883d9696bc516f4cf019/arch/arm64/boot/dts/amlogic/meson-sc2.dtsi#398
Signed-off-by: Mayank Raut <msingh2127@gmail.com>
---
The Amlogic SC2 (S905X4) is a sibling of the S4 (S905Y4/S805X2) with the
same peripheral register map for most blocks. Mainline has no SC2
support yet; this is part of a set of small series adding it, ending
with the SC2 SoC and Jio JMSC200A board device trees.

Testing: Built on next-20261217 with the combined SC2 series.
The revised device tree has not yet been booted on the board.
The Jio JMSC200A leaves the SAR ADC disabled. ADC conversions
were not tested.

Tool use: Claude (Anthropic) and GPT (OpenAI) assisted with porting,
builds, hardware tests and drafting these notes.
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

