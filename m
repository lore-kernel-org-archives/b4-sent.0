From: Nizat Mikayilli <nacht@dxdmail.cc>
Date: Fri, 25 Dec 2026 13:26:42 +0100
Subject: [PATCH v2 1/4] dt-bindings: display: panel: anapass,ana38407: Drop
 vddio-supply
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-gts9wifi-enable-display-v2-1-9753842637b4@dxdmail.cc>
References: <20261225-gts9wifi-enable-display-v2-0-9753842637b4@dxdmail.cc>
In-Reply-To: <20261225-gts9wifi-enable-display-v2-0-9753842637b4@dxdmail.cc>
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Jessica Zhang <jesszhan0024@gmail.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: dri-devel@lists.freedesktop.org, devicetree@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Nizat Mikayilli <nacht@dxdmail.cc>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798201602; l=1428;
 i=nacht@dxdmail.cc; s=20261004; h=from:subject:message-id;
 bh=2uiXVSzCig/kCtEgKtTSqJjl5WbolnE2MRnZBOF+OmY=;
 b=Gu/Ls1n1AlaLHVQF7neiHEDI7qKAj3J+A+WDq7D9rtyECIU+gdzwuoyXJY4Xk/S0vKoS9xqft
 gXWuLFkYvdYA82OUlLTLUIi704ofrqGCqL9VlXqG6EogimBTJAW1lJ8
X-Developer-Key: i=nacht@dxdmail.cc; a=ed25519;
 pk=Kay3P3pOJq5klUD+0/I8QX8JGOh0CeQXEwRVv7CMm4k=
X-Endpoint-Received: by B4 Relay for nacht@dxdmail.cc/20261004 with auth_id=1111
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The panel node in the vendor device tree of the Galaxy Tab S9 Wi-Fi lists
only one supply, which the binding describes as vci. The panel also works
with L12B, the vddio-supply in the example, turned off.

Drop vddio-supply. The binding is new in 7.5 and no device tree uses it
yet.

Fixes: 175aac4cfd77 ("dt-bindings: display: panel: Document Anapass ANA38407 DDIC")
Signed-off-by: Nizat Mikayilli <nacht@dxdmail.cc>
---
 .../devicetree/bindings/display/panel/anapass,ana38407.yaml          | 5 -----
 1 file changed, 5 deletions(-)

diff --git a/Documentation/devicetree/bindings/display/panel/anapass,ana38407.yaml b/Documentation/devicetree/bindings/display/panel/anapass,ana38407.yaml
index 7811ea355026..a5903cdbc5c0 100644
--- a/Documentation/devicetree/bindings/display/panel/anapass,ana38407.yaml
+++ b/Documentation/devicetree/bindings/display/panel/anapass,ana38407.yaml
@@ -29,14 +29,10 @@ properties:
   vci-supply:
     description: Analog voltage rail
 
-  vddio-supply:
-    description: I/O voltage rail
-
 required:
   - compatible
   - reg
   - vci-supply
-  - vddio-supply
   - reset-gpios
 
 unevaluatedProperties: false
@@ -55,7 +51,6 @@ examples:
 
             reset-gpios = <&tlmm 125 GPIO_ACTIVE_LOW>;
             vci-supply = <&panel_vci>;
-            vddio-supply = <&vreg_l12b_1p8>;
 
             port {
                 panel_in: endpoint {

-- 
2.56.1

