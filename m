From: Maksym Holovach <nergzd@nergzd723.xyz>
Date: Wed, 16 Dec 2026 12:27:04 +0200
Subject: [PATCH 2/6] dt-bindings: display: panel: novatek,nt36536: Add CSOT
 XN251
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-iceland-upstream-v1-2-2476ee171ea2@nergzd723.xyz>
References: <20261216-iceland-upstream-v1-0-2476ee171ea2@nergzd723.xyz>
In-Reply-To: <20261216-iceland-upstream-v1-0-2476ee171ea2@nergzd723.xyz>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Jessica Zhang <jesszhan0024@gmail.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Pengyu Luo <mitltlatltl@gmail.com>
Cc: Markuss Broks <markuss.broks@gmail.com>, linux-arm-msm@vger.kernel.org, 
 devicetree@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, Maksym Holovach <nergzd@nergzd723.xyz>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797416846; l=1189;
 i=nergzd@nergzd723.xyz; s=20261216; h=from:subject:message-id;
 bh=KQkl7hmMmBd2+hGCov8bfwF2T/0OX1SR1XFkqOPuLXY=;
 b=nHnEEdOYQWARBtW2IiHyUxSTn1h+Q3vB8NimkR7IfYUumkO8w0Mq8Bsa9ff13Uw9fr99U6ipB
 jG2Nr+lcrjRDs+DCNV3v9FSudKsf0qSp+8m+EGTyf4/TuuAdBswO6eg
X-Developer-Key: i=nergzd@nergzd723.xyz; a=ed25519;
 pk=l4Kv6d/WWY9ktcvzgtfrNUijHOXbS+pA96S64LWOISc=
X-Endpoint-Received: by B4 Relay for nergzd@nergzd723.xyz/20261216 with auth_id=1896
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Document the CSOT XN251, a 3392x2400 dual-link DSI LCD panel driven by
a Novatek NT36536, used in the OnePlus Pad 4.

Signed-off-by: Maksym Holovach <nergzd@nergzd723.xyz>
---
 Documentation/devicetree/bindings/display/panel/novatek,nt36536.yaml | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/Documentation/devicetree/bindings/display/panel/novatek,nt36536.yaml b/Documentation/devicetree/bindings/display/panel/novatek,nt36536.yaml
index 1e86f5329b22..d1b5be7d8f5e 100644
--- a/Documentation/devicetree/bindings/display/panel/novatek,nt36536.yaml
+++ b/Documentation/devicetree/bindings/display/panel/novatek,nt36536.yaml
@@ -13,7 +13,7 @@ description:
   The Novatek NT36536 is a generic DSI Panel IC used to drive dsi
   panels. Support video mode panels from China Star Optoelectronics
   Technology (CSOT), such as PP8807HB1-1 which is a dual-link 10-bit
-  panel.
+  panel, and XN251 which is a dual-link 8-bit panel.
 
 allOf:
   - $ref: panel-common-dual.yaml#
@@ -23,6 +23,7 @@ properties:
     items:
       - enum:
           - csot,pp8807hb1-1
+          - csot,xn251
       - const: novatek,nt36536
 
   reg:

-- 
2.56.1

