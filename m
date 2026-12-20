From: Mayank Raut <msingh2127@gmail.com>
Date: Sun, 20 Dec 2026 13:30:37 +0000
Subject: [PATCH] dt-bindings: usb: amlogic,meson-g12a-usb-ctrl: Add SC2
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-sc2-usb-v1-1-e87b05065763@gmail.com>
X-B4-Tracking: v=1; b=H4sIAHzYJ2sC/yWMQQ6CMBBFr0Jm7SRtg9h4FeOi0w4wLqrpgCEh3
 N1Wlu/n/beDchFWuHc7FP6KyjtXsJcO4hzyxCipMjjjBuucQY0OVyX0qWdPw9X45KHan8KjbP/
 S43myrvTiuLR7MygoI5WQ49ymFqIeM28LnnV7g+P4AYY9QC2SAAAA
X-Change-ID: 20261220-sc2-usb-8d4e8b6508d8
To: Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Neil Armstrong <neil.armstrong@linaro.org>, 
 Kevin Hilman <khilman@baylibre.com>, Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 linux-usb@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-amlogic@lists.infradead.org, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797773438; l=1829;
 i=msingh2127@gmail.com; s=20261216; h=from:subject:message-id;
 bh=rL2AlTMtHPA1i9Nkwt+FJpYzW7IKr24bNcSvoqFxYzU=;
 b=s43XbMbYUywKB3/SMwCYZaKK66bUxFdMDE2fZe7dtIhbQQNPlQYPBne4jLc7zHO1v38FtmkVI
 VUS8Ok7oh/mBwSSLJsHJjRbJmPm+L8xIlNI/Bfi0b29/Ij7GXe9gURt
X-Developer-Key: i=msingh2127@gmail.com; a=ed25519;
 pk=ovdfAebwOSneWpC4XMCc7d3WfD6+yQ/WxX4HXjHzoWc=
X-Endpoint-Received: by B4 Relay for msingh2127@gmail.com/20261216 with auth_id=1898
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The USB glue of the Amlogic SC2 (S905X4) SoC has the G12A register
layout (two USB2 ports, port 1 OTG capable, dwc2 for device mode and
dwc3 for host mode) and works with the G12A driver data. Add it with
the G12A compatible as fallback, like S4.

Signed-off-by: Mayank Raut <msingh2127@gmail.com>
---
The Amlogic SC2 (S905X4) is a sibling of the S4 (S905Y4/S805X2) with the
same peripheral register map for most blocks. Mainline has no SC2
support yet; this is part of a set of small series adding it, ending
with the SC2 SoC and Jio JMSC200A board device trees.

Testing: Built on next-20261217 with the combined SC2 series.
The revised device tree has not yet been booted on the board.

Tool use: Claude (Anthropic) and GPT (OpenAI) assisted with porting,
builds, hardware tests and drafting these notes.
---
 .../devicetree/bindings/usb/amlogic,meson-g12a-usb-ctrl.yaml          | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/Documentation/devicetree/bindings/usb/amlogic,meson-g12a-usb-ctrl.yaml b/Documentation/devicetree/bindings/usb/amlogic,meson-g12a-usb-ctrl.yaml
index 336ed64170c6..4ed59e02f80e 100644
--- a/Documentation/devicetree/bindings/usb/amlogic,meson-g12a-usb-ctrl.yaml
+++ b/Documentation/devicetree/bindings/usb/amlogic,meson-g12a-usb-ctrl.yaml
@@ -40,7 +40,9 @@ properties:
           - amlogic,meson-g12a-usb-ctrl
           - amlogic,meson-a1-usb-ctrl
       - items:
-          - const: amlogic,meson-s4-usb-ctrl
+          - enum:
+              - amlogic,meson-s4-usb-ctrl
+              - amlogic,sc2-usb-ctrl
           - const: amlogic,meson-g12a-usb-ctrl
 
   ranges: true

---
base-commit: 4ec6bc80cce1534fe02ad10f031a47952b7affa7
change-id: 20261220-sc2-usb-8d4e8b6508d8

Best regards,
--  
Mayank Raut <msingh2127@gmail.com>

