From: Chris Jean <gaarai@gaarai.com>
Date: Sat, 26 Dec 2026 11:33:05 -0600
Subject: [PATCH 1/3] dt-bindings: vendor-prefixes: Add Aislpc
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-r36max-st7703-v1-1-cf923fe4b369@gaarai.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798306384; l=988;
 i=gaarai@gaarai.com; s=20261226; h=from:subject:message-id;
 bh=E631cq3iRqAq9fIVPloUfqr15N6ciPk1Nc15wvgzd3k=;
 b=HnXXNOKkofGVUV4xhowFNK8SzXC3jgs6PUbHqqogP36E90bPWAlvG6MFv7A/Qy/EYkVf+xbcb
 XzABbLo/IG6AzNoyq2RB7nJVJkOgaUzQP6HkJ5BsCgSHN6/T4eRSzx3
X-Developer-Key: i=gaarai@gaarai.com; a=ed25519;
 pk=Jlsngc10KV90nc06Nn2tgbDIar86dSCWeODyZ3qZxGw=
X-Endpoint-Received: by B4 Relay for gaarai@gaarai.com/20261226 with auth_id=2001
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a vendor prefix for Aislpc. The R36Max handheld game console is
sold under this name ("AISLPC R36MAX" in its sales listings); the
device itself and its box name no manufacturer.

This patch was prepared with an AI coding assistant (Claude Code,
Claude Opus 5.5); see the cover letter.

Signed-off-by: Chris Jean <gaarai@gaarai.com>
---
 Documentation/devicetree/bindings/vendor-prefixes.yaml | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/Documentation/devicetree/bindings/vendor-prefixes.yaml b/Documentation/devicetree/bindings/vendor-prefixes.yaml
index 6dd6f08e1563..aed80759b75b 100644
--- a/Documentation/devicetree/bindings/vendor-prefixes.yaml
+++ b/Documentation/devicetree/bindings/vendor-prefixes.yaml
@@ -82,6 +82,8 @@ patternProperties:
     description: AESOP Embedded Forum
   "^airoha,.*":
     description: Airoha
+  "^aislpc,.*":
+    description: Aislpc
   "^al,.*":
     description: Annapurna Labs
   "^alcatel,.*":

-- 
2.53.0

