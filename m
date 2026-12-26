From: Chris Jean <gaarai@gaarai.com>
Date: Sat, 26 Dec 2026 11:33:06 -0600
Subject: [PATCH 2/3] dt-bindings: display: panel: rocktech,jh057n00900: Add
 Aislpc R36Max panel
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-r36max-st7703-v1-2-cf923fe4b369@gaarai.com>
References: <20261226-r36max-st7703-v1-0-cf923fe4b369@gaarai.com>
In-Reply-To: <20261226-r36max-st7703-v1-0-cf923fe4b369@gaarai.com>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 =?utf-8?q?Guido_G=C3=BCnther?= <agx@sigxcpu.org>, 
 Purism Kernel Team <kernel@puri.sm>, Ondrej Jirman <megi@xff.cz>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Jessica Zhang <jesszhan0024@gmail.com>, David Airlie <airlied@gmail.com>, 
 Simona Vetter <simona@ffwll.ch>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 Heiko Stuebner <heiko@sntech.de>
Cc: devicetree@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 linux-arm-kernel@lists.infradead.org, linux-rockchip@lists.infradead.org, 
 Chris Jean <gaarai@gaarai.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798306384; l=1077;
 i=gaarai@gaarai.com; s=20261226; h=from:subject:message-id;
 bh=i5YjeLUU/pDtIMI1iDZ+zFFp8O4a91J+wNisxgk8g4E=;
 b=hBpMB2oIPDCm5cuvVtqjauY8JFa9ZMQqWUvrVOt9onmjUW5Q+fEgUqB8JjDprjFQgk+JqVi76
 fVVSpFImivSAA1Hp1hzMR3xbXm4eeHrFK3zEkkcq9C8ZIva09k9wGRo
X-Developer-Key: i=gaarai@gaarai.com; a=ed25519;
 pk=Jlsngc10KV90nc06Nn2tgbDIar86dSCWeODyZ3qZxGw=
X-Endpoint-Received: by B4 Relay for gaarai@gaarai.com/20261226 with auth_id=2001
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the compatible for the 4.0" 720x720 Sitronix ST7703 based panel of
the Aislpc R36Max handheld game console.

This patch was prepared with an AI coding assistant (Claude Code,
Claude Opus 5.5); see the cover letter.

Signed-off-by: Chris Jean <gaarai@gaarai.com>
---
 .../devicetree/bindings/display/panel/rocktech,jh057n00900.yaml         | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/Documentation/devicetree/bindings/display/panel/rocktech,jh057n00900.yaml b/Documentation/devicetree/bindings/display/panel/rocktech,jh057n00900.yaml
index b05f3e8cfcd4..b6eb20487fea 100644
--- a/Documentation/devicetree/bindings/display/panel/rocktech,jh057n00900.yaml
+++ b/Documentation/devicetree/bindings/display/panel/rocktech,jh057n00900.yaml
@@ -20,6 +20,8 @@ allOf:
 properties:
   compatible:
     enum:
+      # Aislpc R36Max 4.0" 720x720 TFT LCD panel
+      - aislpc,r36max-panel
       # Anberic RG353V-V2 5.0" 640x480 TFT LCD panel
       - anbernic,rg353v-panel-v2
       # AYANEO Pocket DS lower 5.0" 1024x768 IPS LCD panel

-- 
2.53.0

