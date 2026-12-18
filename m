From: Ao Xu <ao.xu@amlogic.com>
Date: Fri, 18 Dec 2026 13:47:52 +0000
Subject: [PATCH 01/20] dt-bindings: display: meson-vpu: allow RDMA
 interrupt
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-meson-vpu-pipeline-v1-1-f693ed1dc1d9@amlogic.com>
References: <20261218-meson-vpu-pipeline-v1-0-f693ed1dc1d9@amlogic.com>
In-Reply-To: <20261218-meson-vpu-pipeline-v1-0-f693ed1dc1d9@amlogic.com>
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Kevin Hilman <khilman@baylibre.com>, 
 Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>
Cc: dri-devel@lists.freedesktop.org, linux-amlogic@lists.infradead.org, 
 devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-kernel@vger.kernel.org, Ao Xu <ao.xu@amlogic.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797601674; l=1465;
 i=ao.xu@amlogic.com; s=20261218; h=from:subject:message-id;
 bh=+2LoB5LUnbi4MzZhRHp8I0NprjD9eIoOnf1aLW0y+PA=;
 b=JQgCBUOmmmVAt8lWnkKLDKjNS2uB1uIbUqBB9RnNcFtHtuaeGDGrQtboS5EDoUbxb42rqiMEI
 BhH8vexvMH8A83+IEeC02ms2LMv6dPVI/eUKQT58262g+z36jNTABDR
X-Developer-Key: i=ao.xu@amlogic.com; a=ed25519;
 pk=duGfCOpxaKU6Z7ie8DKxuMHm87VSiFTXpNSxnh6xZbQ=
X-Endpoint-Received: by B4 Relay for ao.xu@amlogic.com/20261218 with auth_id=1920
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Amlogic VPU embeds a Register DMA (RDMA) that can replay register
writes on VSYNC events. On GX and G12 SoCs, the RDMA completion
interrupt is a separate GIC SPI (SPI 89) in addition to the existing
VENC VSYNC interrupt (SPI 3).

The current binding restricts the VPU node to a single interrupt.
Relax the constraint to allow one or two interrupts, with the second
being the RDMA interrupt, and add interrupt-names so thedriver can
look up the RDMA interrupt by name. Existing DTS files that only
specify the VSYNC interrupt remain valid.

Signed-off-by: Ao Xu <ao.xu@amlogic.com>
---
 .../devicetree/bindings/display/amlogic,meson-vpu.yaml        | 11 ++++++++++-
 1 file changed, 10 insertions(+), 1 deletion(-)

diff --git a/Documentation/devicetree/bindings/display/amlogic,meson-vpu.yaml b/Documentation/devicetree/bindings/display/amlogic,meson-vpu.yaml
index 3ae45db85ea7..808b00dbe226 100644
--- a/Documentation/devicetree/bindings/display/amlogic,meson-vpu.yaml
+++ b/Documentation/devicetree/bindings/display/amlogic,meson-vpu.yaml
@@ -75,7 +75,16 @@ properties:
       - const: hhi
 
   interrupts:
-    maxItems: 1
+    minItems: 1
+    items:
+      - description: VENC VSYNC interrupt
+      - description: RDMA interrupt
+
+  interrupt-names:
+    minItems: 1
+    items:
+      - const: vsync
+      - const: rdma
 
   amlogic,canvas:
     description: should point to a canvas provider node

-- 
2.53.0

