From: Brad Fitzpatrick <brad@danga.com>
Date: Sun, 27 Dec 2026 15:29:51 +0000
Subject: [PATCH 1/2] dt-bindings: display: vop2: require the output
 interface id in port endpoints
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-bradfitz-vop2-endpoint-interface-id-v1-1-e8f250e11f17@danga.com>
References: <20261227-bradfitz-vop2-endpoint-interface-id-v1-0-e8f250e11f17@danga.com>
In-Reply-To: <20261227-bradfitz-vop2-endpoint-interface-id-v1-0-e8f250e11f17@danga.com>
To: devicetree@vger.kernel.org, Sandy Huang <hjc@rock-chips.com>, 
 =?utf-8?q?Heiko_St=C3=BCbner?= <heiko@sntech.de>, 
 Andy Yan <andyshrk@163.com>, Chaoyi Chen <chaoyi.chen@rock-chips.com>, 
 Damon Ding <damon.ding@rock-chips.com>, David Airlie <airlied@gmail.com>, 
 Simona Vetter <simona@ffwll.ch>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, devicetree@vger.kernel.org
Cc: Shawn Lin <shawn.lin@rock-chips.com>, dri-devel@lists.freedesktop.org, 
 linux-rockchip@lists.infradead.org, linux-arm-kernel@lists.infradead.org, 
 Shawn Lin <shawn.lin@rock-chips.com>, Brad Fitzpatrick <brad@danga.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798385390; l=2326;
 i=brad@danga.com; s=20261011; h=from:subject:message-id;
 bh=I6wK3HW/U28Dntnvz98xV4NmUjtA6+Qp+3wT6d9JCNc=;
 b=rSgHQ5AYsR+deUwyLNMkviGpmEItU8TuDQ6knAJwLsthq9pMRlk5QMLC6j+++EyISKP2B00eG
 wy8t6LzLMLxBzr4M9wa+PPqJVVr+ZvDNEiNHLbmSXm3tJ9cgXuq9Cgh
X-Developer-Key: i=brad@danga.com; a=ed25519;
 pk=RL25YdOUenVJzQaiZDrw/Aqu9ZEwUQBon30yMHGsIKY=
X-Endpoint-Received: by B4 Relay for brad@danga.com/20261011 with auth_id=2018
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The reg of an endpoint under a VOP2 video port is the output interface
id (ROCKCHIP_VOP2_EP_* from include/dt-bindings/soc/rockchip,vop2.h),
not an endpoint index. rockchip_drm_encoder_set_crtc_endpoint_id()
parses it to decide which interface mux to program, and id 0 is not a
valid interface.

The NanoPi R3S (RK3566) dts ships its HDMI port disabled with no
endpoints, so I wired it up myself and got the vp0 endpoint wrong:
reg = <0> instead of the interface id. It passes dtbs_check, but at
runtime the interface mux is never programmed and the real cause hides
behind "Invalid interface id 0 on vp0" followed by port mux done
timeouts and flip_done warnings that look like a VOP2 timing bug.

I verified dtbs_check still passes on the 130 in-tree arm64 dtbs with
a vop2.

Signed-off-by: Brad Fitzpatrick <brad@danga.com>
---
 .../bindings/display/rockchip/rockchip-vop2.yaml       | 18 ++++++++++++++++++
 1 file changed, 18 insertions(+)

diff --git a/Documentation/devicetree/bindings/display/rockchip/rockchip-vop2.yaml b/Documentation/devicetree/bindings/display/rockchip/rockchip-vop2.yaml
index 93da1fb9adc47..4805b4a49e7f7 100644
--- a/Documentation/devicetree/bindings/display/rockchip/rockchip-vop2.yaml
+++ b/Documentation/devicetree/bindings/display/rockchip/rockchip-vop2.yaml
@@ -112,6 +112,24 @@ properties:
         $ref: /schemas/graph.yaml#/properties/port
         description: Output endpoint of VP0/1/2/3.
 
+        patternProperties:
+          "^endpoint(@[0-9a-f]+)?$":
+            $ref: /schemas/graph.yaml#/properties/endpoint
+            description: |
+              Connection to one of the VOP2 output interfaces. The reg
+              value is the interface id, one of the ROCKCHIP_VOP2_EP_*
+              defines from dt-bindings/soc/rockchip,vop2.h, and not an
+              endpoint index: the rockchip DRM code parses it to decide
+              which interface mux to program. Interface id 0 is not
+              valid, and a missing reg parses as 0, so both leave the
+              interface never enabled behind a misleading port mux
+              timeout.
+            properties:
+              reg:
+                minimum: 1
+            required:
+              - reg
+
     required:
       - port@0
 

-- 
2.43.0

