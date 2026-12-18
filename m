From: Haipeng Lin <jimmie.lin@gmail.com>
Date: Fri, 18 Dec 2026 00:02:08 -0500
Subject: [PATCH 2/6] dt-bindings: watchdog: mediatek,mtk-wdt: add MT6835
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-b4-mt6835-minimal-v1-2-3020a777e8e6@gmail.com>
References: <20261218-b4-mt6835-minimal-v1-0-3020a777e8e6@gmail.com>
In-Reply-To: <20261218-b4-mt6835-minimal-v1-0-3020a777e8e6@gmail.com>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Sean Wang <sean.wang@mediatek.com>, 
 Wim Van Sebroeck <wim@linux-watchdog.org>, 
 Guenter Roeck <linux@roeck-us.net>, 
 Daniel Lezcano <daniel.lezcano@kernel.org>, 
 Thomas Gleixner <tglx@kernel.org>
Cc: devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 linux-watchdog@vger.kernel.org, Haipeng Lin <jimmie.lin@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797570141; l=1066;
 i=jimmie.lin@gmail.com; s=20261011; h=from:subject:message-id;
 bh=gPJ5Pn+1071L5aQC4r2o+3U60hSv+LYzxIxYMvgSg6Q=;
 b=vqgcUop+WIgaGyJYogwPMn86YEMz7GrkLM+8oQ9RxogA/X/aH1TMuSiWEJNfFvzOfPOrP2u0o
 hok3JUp6pfgCegwdOrgWLOvzmsbMXxGTgN1x7aff+1kUK5AO2dVT6Uc
X-Developer-Key: i=jimmie.lin@gmail.com; a=ed25519;
 pk=3KDRF1RQ/9A7ZUVTdRVEZnVrGltdmq1bRocsOYeXezI=
X-Endpoint-Received: by B4 Relay for jimmie.lin@gmail.com/20261011 with auth_id=1164
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a standalone compatible string for the MediaTek MT6835 (Dimensity
6300) TOPRGU watchdog.

MediaTek's downstream kernel does not define a TOPRGU reset table for
MT6835, so we do not fall back to mediatek,mt6589-wdt because that
compatible implies MT6589's TOPRGU reset lines.

Signed-off-by: Haipeng Lin <jimmie.lin@gmail.com>
---
 Documentation/devicetree/bindings/watchdog/mediatek,mtk-wdt.yaml | 1 +
 1 file changed, 1 insertion(+)

diff --git a/Documentation/devicetree/bindings/watchdog/mediatek,mtk-wdt.yaml b/Documentation/devicetree/bindings/watchdog/mediatek,mtk-wdt.yaml
index f9b725592c27..7673d9b4346a 100644
--- a/Documentation/devicetree/bindings/watchdog/mediatek,mtk-wdt.yaml
+++ b/Documentation/devicetree/bindings/watchdog/mediatek,mtk-wdt.yaml
@@ -24,6 +24,7 @@ properties:
           - mediatek,mt6589-wdt
           - mediatek,mt6735-wdt
           - mediatek,mt6795-wdt
+          - mediatek,mt6835-wdt
           - mediatek,mt7986-wdt
           - mediatek,mt7988-wdt
           - mediatek,mt8167-wdt

-- 
2.56.1

