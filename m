From: Mayank Raut <msingh2127@gmail.com>
Date: Mon, 21 Dec 2026 12:04:38 +0000
Subject: [PATCH] dt-bindings: rng: amlogic,meson-rng: Add Amlogic SC2
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-sc2-rng-v1-1-e62de520b593@gmail.com>
X-B4-Tracking: v=1; b=H4sIANUVKWsC/yWMSw7CMAwFr1J5jSVi2vK5CmKRGKc1i4DigipVv
 TtJu5ynebOASVYxuDULZPmp6TsVcIcGePRpENRnYaAj9Y7IoTFhTgN2IV5O3HHs+QrF/mSJOm+
 l+2Nn+4aX8FTv1QjeBEP2icc61VBoMck84V53Z1jXPyebx06SAAAA
X-Change-ID: 20261221-sc2-rng-5bf83c5cf6c9
To: Olivia Mackall <olivia@selenic.com>, 
 Herbert Xu <herbert@gondor.apana.org.au>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>
Cc: Kevin Hilman <khilman@baylibre.com>, 
 Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 linux-crypto@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-amlogic@lists.infradead.org, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797854679; l=1881;
 i=msingh2127@gmail.com; s=20261216; h=from:subject:message-id;
 bh=oV90oJNvxBad3POKILgWrYdDrLEgL0mMCedNl3VcRUQ=;
 b=asz1pxPM3H5q80m2qR+jnxZ7/Z1c1z0xIpEG9J98yHIsWEqx11Ymi7qYAJ0G35dWP5/yjDDZl
 fLysQJk+XDdDTLcH3A2aQMbEPNkspzQ/P0+gCE0fW4/4ok9f9pnSIXW
X-Developer-Key: i=msingh2127@gmail.com; a=ed25519;
 pk=ovdfAebwOSneWpC4XMCc7d3WfD6+yQ/WxX4HXjHzoWc=
X-Endpoint-Received: by B4 Relay for msingh2127@gmail.com/20261216 with auth_id=1898
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Amlogic SC2 (S905X4) hardware RNG works with the S4 driver's
status polling and data read sequence. Document amlogic,sc2-rng with
amlogic,meson-s4-rng as the fallback to select that implementation.

Signed-off-by: Mayank Raut <msingh2127@gmail.com>
---
The Amlogic SC2 (S905X4) is a sibling of the S4 (S905Y4/S805X2) with the
same peripheral register map for most blocks. Mainline has no SC2
support yet; this is part of a set of small series adding it, ending
with the SC2 SoC and Jio JMSC200A board device trees.

Testing: Built on next-20261217 with the combined SC2 series.
The revised device tree has not yet been booted on the board.
With the earlier SC2 compatible spelling and the same S4 fallback,
a 64-byte read from /dev/hwrng succeeded on a Jio JMSC200A.

Tool use: Claude (Anthropic) and GPT (OpenAI) assisted with porting,
builds, hardware tests and drafting these notes.
---
 Documentation/devicetree/bindings/rng/amlogic,meson-rng.yaml | 10 +++++++---
 1 file changed, 7 insertions(+), 3 deletions(-)

diff --git a/Documentation/devicetree/bindings/rng/amlogic,meson-rng.yaml b/Documentation/devicetree/bindings/rng/amlogic,meson-rng.yaml
index f03b87e1b01c..63634074e78f 100644
--- a/Documentation/devicetree/bindings/rng/amlogic,meson-rng.yaml
+++ b/Documentation/devicetree/bindings/rng/amlogic,meson-rng.yaml
@@ -12,9 +12,13 @@ maintainers:
 
 properties:
   compatible:
-    enum:
-      - amlogic,meson-rng
-      - amlogic,meson-s4-rng
+    oneOf:
+      - enum:
+          - amlogic,meson-rng
+          - amlogic,meson-s4-rng
+      - items:
+          - const: amlogic,sc2-rng
+          - const: amlogic,meson-s4-rng
 
   reg:
     maxItems: 1

---
base-commit: 4ec6bc80cce1534fe02ad10f031a47952b7affa7
change-id: 20261221-sc2-rng-5bf83c5cf6c9

Best regards,
--  
Mayank Raut <msingh2127@gmail.com>

