From: Mayank Raut <msingh2127@gmail.com>
Date: Sun, 20 Dec 2026 13:22:40 +0000
Subject: [PATCH 2/2] dt-bindings: arm: amlogic: meson-gx-ao-secure: Add
 Amlogic SC2
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-sc2-soc-v1-2-0aa7688ec65a@gmail.com>
References: <20261220-sc2-soc-v1-0-0aa7688ec65a@gmail.com>
In-Reply-To: <20261220-sc2-soc-v1-0-0aa7688ec65a@gmail.com>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>
Cc: Kevin Hilman <khilman@baylibre.com>, 
 Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-amlogic@lists.infradead.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797772960; l=1013;
 i=msingh2127@gmail.com; s=20261216; h=from:subject:message-id;
 bh=6LLcoevUI4AiGzex+qG18zrpZbCPWC6asSNfG1F21T8=;
 b=rtLSmNkYJvOSQTJ5h9gCbrBK/5mnBPBJrP5cuA0PZBZPVBQEuqugsPRYJbAUmlO9gYWMNCQBo
 f0w7GI2b9x5ApA3zcQkA/alCV+oBv9f+xSGAVlyomLxVwskWXVuJPpi
X-Developer-Key: i=msingh2127@gmail.com; a=ed25519;
 pk=ovdfAebwOSneWpC4XMCc7d3WfD6+yQ/WxX4HXjHzoWc=
X-Endpoint-Received: by B4 Relay for msingh2127@gmail.com/20261216 with auth_id=1898
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the amlogic,sc2-ao-secure compatible for the Amlogic SC2 (S905X4)
SoC. Use amlogic,meson-gx-ao-secure as the fallback, as on S4.

Signed-off-by: Mayank Raut <msingh2127@gmail.com>
---
 .../devicetree/bindings/arm/amlogic/amlogic,meson-gx-ao-secure.yaml      | 1 +
 1 file changed, 1 insertion(+)

diff --git a/Documentation/devicetree/bindings/arm/amlogic/amlogic,meson-gx-ao-secure.yaml b/Documentation/devicetree/bindings/arm/amlogic/amlogic,meson-gx-ao-secure.yaml
index fa7c403c874a..4ae71511c6cd 100644
--- a/Documentation/devicetree/bindings/arm/amlogic/amlogic,meson-gx-ao-secure.yaml
+++ b/Documentation/devicetree/bindings/arm/amlogic/amlogic,meson-gx-ao-secure.yaml
@@ -34,6 +34,7 @@ properties:
               - amlogic,a4-ao-secure
               - amlogic,c3-ao-secure
               - amlogic,s4-ao-secure
+              - amlogic,sc2-ao-secure
               - amlogic,s6-ao-secure
               - amlogic,s7-ao-secure
               - amlogic,s7d-ao-secure

-- 
2.43.0

