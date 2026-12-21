From: Mayank Raut <msingh2127@gmail.com>
Date: Mon, 21 Dec 2026 09:27:07 +0000
Subject: [PATCH] dt-bindings: watchdog: amlogic,meson-gxbb-wdt: Add Amlogic
 SC2
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-sc2-wdt-v1-1-390c13a0ef4f@gmail.com>
X-B4-Tracking: v=1; b=H4sIAOrwKGsC/yWMSw7CMAwFr1J5jSXHaovgKohFPi4Ni4DiFCpVv
 TsJXc7TvNlAJUdRuHYbZPlEja9UwZw68LNND8EYKgMTj4aZUD3jNxQchj6Q0IWYAlT7nWWK679
 0ux+si3uKL+3eDGdV0GWb/NymFnI9JlkLHnVzhn3/AfW/t6CSAAAA
X-Change-ID: 20261220-sc2-wdt-554d0e09020d
To: Wim Van Sebroeck <wim@linux-watchdog.org>, 
 Guenter Roeck <linux@roeck-us.net>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Neil Armstrong <neil.armstrong@linaro.org>, 
 Kevin Hilman <khilman@baylibre.com>, Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 linux-watchdog@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-amlogic@lists.infradead.org, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797845230; l=1772;
 i=msingh2127@gmail.com; s=20261216; h=from:subject:message-id;
 bh=4j+J/8iXuzYoWTpFjqfrakktrECc4bF0SLttvebqob0=;
 b=R2r3dHsPv33pbgBwsnGiY6JkXiF5Nb/yX1zvNr4MLWQIU58SZLcJ1Bu/c3pdnjvY4YB37nxYb
 dfIe6YnfmaAALY0Fr+HFd1WilfqsP1XP91Of45rlaAwcMui4ds9y+2b
X-Developer-Key: i=msingh2127@gmail.com; a=ed25519;
 pk=ovdfAebwOSneWpC4XMCc7d3WfD6+yQ/WxX4HXjHzoWc=
X-Endpoint-Received: by B4 Relay for msingh2127@gmail.com/20261216 with auth_id=1898
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Amlogic SC2 (S905X4) watchdog uses bit 22 of the control register
for reset selection, as on T7, rather than bit 21 as on GXBB. Use
amlogic,t7-wdt as the fallback, following the S4 binding.

Link: https://nest-open-source.googlesource.com/manifest_repos/kernel/+/3826944a9160b6e9b8cc883d9696bc516f4cf019/drivers/watchdog/meson_gxbb_wdt.c#162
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
 Documentation/devicetree/bindings/watchdog/amlogic,meson-gxbb-wdt.yaml | 1 +
 1 file changed, 1 insertion(+)

diff --git a/Documentation/devicetree/bindings/watchdog/amlogic,meson-gxbb-wdt.yaml b/Documentation/devicetree/bindings/watchdog/amlogic,meson-gxbb-wdt.yaml
index d0eff1ea52b4..ba4e2ec71b51 100644
--- a/Documentation/devicetree/bindings/watchdog/amlogic,meson-gxbb-wdt.yaml
+++ b/Documentation/devicetree/bindings/watchdog/amlogic,meson-gxbb-wdt.yaml
@@ -24,6 +24,7 @@ properties:
               - amlogic,a4-wdt
               - amlogic,c3-wdt
               - amlogic,s4-wdt
+              - amlogic,sc2-wdt
           - const: amlogic,t7-wdt
 
   reg:

---
base-commit: 4ec6bc80cce1534fe02ad10f031a47952b7affa7
change-id: 20261220-sc2-wdt-554d0e09020d

Best regards,
--  
Mayank Raut <msingh2127@gmail.com>

