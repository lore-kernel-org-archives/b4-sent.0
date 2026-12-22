From: Mayank Raut <msingh2127@gmail.com>
Date: Tue, 22 Dec 2026 09:07:45 +0000
Subject: [PATCH v2] dt-bindings: reset: amlogic,meson-reset: Add SC2
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-sc2-reset-v2-1-e9f9bf2457d6@gmail.com>
X-B4-Tracking: v=1; b=H4sIAOA9KmsC/22OzQ6CMBAGX4X07Bpa+RFPvofh0C4L1Egx3Uowh
 HeXokePs5nMt4tg8pZYXJJFeJos29FtoA6JwF67jsA2GwuVqkIqWQGjAk9MAVA3ssAcTVq0YvO
 fnlo7761b/WV+mTthiIFoGM0ExmuHfTzFlMnA0Rzg1y+j1lsOo3/vP00y5v7NTxJSKLNMVtVJY
 X7Or92g7eOI4yDqdV0/uLbbltsAAAA=
X-Change-ID: 20261219-sc2-reset-cad16c5cb06f
In-Reply-To: <20261219-sc2-reset-v1-0-74419932c585@gmail.com>
References: <20261219-sc2-reset-v1-0-74419932c585@gmail.com>
To: Philipp Zabel <p.zabel@pengutronix.de>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Neil Armstrong <neil.armstrong@linaro.org>, 
 Kevin Hilman <khilman@baylibre.com>, Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-amlogic@lists.infradead.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797930465; l=2185;
 i=msingh2127@gmail.com; s=20261216; h=from:subject:message-id;
 bh=VJkIKLQ/l9w3RA9TWD4Bft8fh7IQc3fVWGYzgZ1BZ08=;
 b=jxqk/6Jq+ZC9qsuZNXD8FohE/JUOU9YWVjlLRmL7VLnx6beGwE1e+OuHYWdSy5u5S10JIAUG3
 eGRErjxD6mHCQOPgvJqQ5ofJrvL/Da17yxd6QyJdu9UUZ0zPU3WMvL5
X-Developer-Key: i=msingh2127@gmail.com; a=ed25519;
 pk=ovdfAebwOSneWpC4XMCc7d3WfD6+yQ/WxX4HXjHzoWc=
X-Endpoint-Received: by B4 Relay for msingh2127@gmail.com/20261216 with auth_id=1898
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The SC2 reset controller shares the S4 register layout and numbering
for common reset lines. Use amlogic,meson-s4-reset as a fallback, as
on A4 and A5, so the existing S4 driver can bind without changes.

Signed-off-by: Mayank Raut <msingh2127@gmail.com>
---
Testing: Booted the combined SC2 series on next-20261217 on a Jio
JMSC200A. Unused clock and power domain shutdown were disabled.
The reset controller bound using the S4 fallback. USB gadget
networking worked. Individual reset lines were not tested.

Tool use: Claude (Anthropic) and GPT (OpenAI) assisted with porting,
review, builds, hardware tests and drafting the submission.
---
Changes in v2:
- Use amlogic,sc2-reset with amlogic,meson-s4-reset as fallback.
- Drop the driver patch; the existing S4 match is sufficient.
- Link to v1: https://lore.kernel.org/r/20261219-sc2-reset-v1-0-74419932c585@gmail.com

To: Philipp Zabel <p.zabel@pengutronix.de>
To: Rob Herring <robh@kernel.org>
To: Krzysztof Kozlowski <krzk+dt@kernel.org>
To: Conor Dooley <conor+dt@kernel.org>
To: Neil Armstrong <neil.armstrong@linaro.org>
To: Kevin Hilman <khilman@baylibre.com>
To: Jerome Brunet <jbrunet@baylibre.com>
To: Martin Blumenstingl <martin.blumenstingl@googlemail.com>
Cc: devicetree@vger.kernel.org
Cc: linux-arm-kernel@lists.infradead.org
Cc: linux-amlogic@lists.infradead.org
---
 Documentation/devicetree/bindings/reset/amlogic,meson-reset.yaml | 1 +
 1 file changed, 1 insertion(+)

diff --git a/Documentation/devicetree/bindings/reset/amlogic,meson-reset.yaml b/Documentation/devicetree/bindings/reset/amlogic,meson-reset.yaml
index 150e95c0d9be..572e93040e80 100644
--- a/Documentation/devicetree/bindings/reset/amlogic,meson-reset.yaml
+++ b/Documentation/devicetree/bindings/reset/amlogic,meson-reset.yaml
@@ -25,6 +25,7 @@ properties:
           - enum:
               - amlogic,a4-reset
               - amlogic,a5-reset
+              - amlogic,sc2-reset
           - const: amlogic,meson-s4-reset
 
   reg:

---
base-commit: 4ec6bc80cce1534fe02ad10f031a47952b7affa7
change-id: 20261219-sc2-reset-cad16c5cb06f

Best regards,
--  
Mayank Raut <msingh2127@gmail.com>

