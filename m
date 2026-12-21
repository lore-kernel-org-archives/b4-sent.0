From: Mayank Raut <msingh2127@gmail.com>
Date: Mon, 21 Dec 2026 12:01:09 +0000
Subject: [PATCH] dt-bindings: media: amlogic,meson6-ir: Add Amlogic SC2
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-sc2-ir-v1-1-218f266fdbb3@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAQVKWsC/yWMQQ7CMAwEv1L5jCVi2pTyFcQhCYaaQ0B2QZWq/
 p2kPc5qdhYwVmGDS7OA8k9M3rmAOzSQxpCfjHIvDHQk74gcWiIUxfNAPvXhNPiugyJ/lB8yb6H
 rbWf7xhenqb6rEYMxRg05jXWqndhi5nnCPe56WNc/5Rj69JEAAAA=
X-Change-ID: 20261221-sc2-ir-8926c7a39655
To: Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Neil Armstrong <neil.armstrong@linaro.org>, 
 Kevin Hilman <khilman@baylibre.com>, Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 linux-media@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-amlogic@lists.infradead.org, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797854470; l=2170;
 i=msingh2127@gmail.com; s=20261216; h=from:subject:message-id;
 bh=bKB45XXfMETypPMvRR1Yl/gMQED46oIUQXomGykmZFw=;
 b=H0SZ8rVD/4eTxZVuqtuhvuGGNvoVNErhuGgQiwhihRJ2/HHHEYiJcKTtJr0ky9dB0cfkKXQvn
 jt//zH4x3EOBBZxTB9NmzCCKJFT0UERJC/80N1wnVz9GcqMuZgwsEoJ
X-Developer-Key: i=msingh2127@gmail.com; a=ed25519;
 pk=ovdfAebwOSneWpC4XMCc7d3WfD6+yQ/WxX4HXjHzoWc=
X-Endpoint-Received: by B4 Relay for msingh2127@gmail.com/20261216 with auth_id=1898
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Amlogic's SC2 (S905X4) and S4 device trees use the same IR receiver
binding, register ranges and NEC decoder configuration. Document
amlogic,sc2-ir with amlogic,meson-s4-ir as the fallback to select the
existing hardware decoder support.

Link: https://nest-open-source.googlesource.com/manifest_repos/kernel/+/3826944a9160b6e9b8cc883d9696bc516f4cf019/arch/arm64/boot/dts/amlogic/meson-sc2.dtsi#1440
Link: https://nest-open-source.googlesource.com/manifest_repos/kernel/+/3826944a9160b6e9b8cc883d9696bc516f4cf019/arch/arm64/boot/dts/amlogic/meson-s4.dtsi#1774
Signed-off-by: Mayank Raut <msingh2127@gmail.com>
---
The Amlogic SC2 (S905X4) is a sibling of the S4 (S905Y4/S805X2) with the
same peripheral register map for most blocks. Mainline has no SC2
support yet; this is part of a set of small series adding it, ending
with the SC2 SoC and Jio JMSC200A board device trees.

Testing: Built on next-20261217 with the combined SC2 series.
The revised device tree has not yet been booted on the board.
The IR receiver is disabled on the Jio JMSC200A. IR reception
and hardware decoding were not tested.

Tool use: Claude (Anthropic) and GPT (OpenAI) assisted with porting,
builds, hardware tests and drafting these notes.
---
 Documentation/devicetree/bindings/media/amlogic,meson6-ir.yaml | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/Documentation/devicetree/bindings/media/amlogic,meson6-ir.yaml b/Documentation/devicetree/bindings/media/amlogic,meson6-ir.yaml
index 27c89f8f8c3d..ffc41b594427 100644
--- a/Documentation/devicetree/bindings/media/amlogic,meson6-ir.yaml
+++ b/Documentation/devicetree/bindings/media/amlogic,meson6-ir.yaml
@@ -20,6 +20,9 @@ properties:
           - amlogic,meson8b-ir
           - amlogic,meson-gxbb-ir
           - amlogic,meson-s4-ir
+      - items:
+          - const: amlogic,sc2-ir
+          - const: amlogic,meson-s4-ir
       - items:
           - const: amlogic,meson-gx-ir
           - const: amlogic,meson-gxbb-ir

---
base-commit: 4ec6bc80cce1534fe02ad10f031a47952b7affa7
change-id: 20261221-sc2-ir-8926c7a39655

Best regards,
--  
Mayank Raut <msingh2127@gmail.com>

