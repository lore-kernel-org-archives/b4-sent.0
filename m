From: Chiyuki Akatsuki <thesnowfield@sakurapi.org>
Date: Sun, 06 Dec 2026 19:17:10 +0800
Subject: [PATCH 1/3] dt-bindings: display: rockchip-vop: Add RK3308 support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-b4-rk3308-vop-v1-1-f686c327e0e7@sakurapi.org>
References: <20261206-b4-rk3308-vop-v1-0-f686c327e0e7@sakurapi.org>
In-Reply-To: <20261206-b4-rk3308-vop-v1-0-f686c327e0e7@sakurapi.org>
To: Sandy Huang <hjc@rock-chips.com>, Heiko Stuebner <heiko@sntech.de>, 
 Andy Yan <andyshrk@163.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Chaoyi Chen <chaoyi.chen@rock-chips.com>, 
 Damon Ding <damon.ding@rock-chips.com>
Cc: Yuanpai Zhang <ssp97@sakurapi.org>, dri-devel@lists.freedesktop.org, 
 devicetree@vger.kernel.org, linux-rockchip@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Chiyuki Akatsuki <thesnowfield@sakurapi.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=963;
 i=thesnowfield@sakurapi.org; h=from:subject:message-id;
 bh=cerGCLWAHc39JlEjpTeWtvOWM+ZlAU6EnpyT/Itq3IY=;
 b=owEBbQKS/ZANAwAKAf0QWRfOSKdCAcsmYgBrFUQ3Td2/RtfKO2lgtGRI7ZHAQuWh8SSiJ3JLR
 as4JQd6VqmJAjMEAAEKAB0WIQTMQFercuRbcSOsU3v9EFkXzkinQgUCaxVENwAKCRD9EFkXzkin
 Qi15D/9T4oJDirGEIeWCEsixG5lycFY2U7MQ+M53Qz0ydygH5BVQntEEMMIfTrA0u2glR5MkvpU
 AvgZhoUtIVw4epMmX1gEQtXlUrqNKPUj73chFkk78eudOyHDeuxSvShUKBVrnYWYidaow4R4f+p
 NmpIpie8SwEfftLip7xi3Jf4n+pi7EsX9Uvk6IFmKNEaRcizwbivV8z2jEVoVQqDqSB4VHk4Qza
 wDAB9X691FpD2hn5NuERoTkhuE4QbeFgzxvUSYRLECXHwu3s6Ce/ejUSdlDQOZx+dbdUOy9mtqT
 4DARFPNIeDAO050GJ2qYn7UdVrqM4FxZzlvew65XhNaY788QLkTd9XHZVOxTdWNlSVzImDMSsPN
 UKOXpOzDTQJHaN2MeuvAOIPDCLhcNPsY31HJijc1A7Yr4bj6Va/l94TFuohklpu3d6h7WQCIEzh
 sWbpASxWgJJsrvPwZJceqqKWvf97PLlB9qAIsuYp9Rkf+19vVx1QrmKAkL+Isys4PKGg7A6Vj0Q
 LOoo3kl3Ka/kHXnycjd1Ruv7G01vlI2RlIYXH9OU6S2f5emHuPPJUObsnXYZA96YueCT9OGFrrN
 ybgQ3K6GVmYtsLbIQvYoV8Yu65aGH0dQpLyabjeku7od9gE3wxnq3c6nT08YjYMTt1IZJ1usyHH
 aJGK/qaC1agANaw==
X-Developer-Key: i=thesnowfield@sakurapi.org; a=openpgp;
 fpr=CC4057AB72E45B7123AC537BFD105917CE48A742
X-Endpoint-Received: by B4 Relay for thesnowfield@sakurapi.org/default with auth_id=1762
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the compatible string for the Rockchip RK3308 Video Output
Processor (VOP).

Co-developed-by: Yuanpai Zhang <ssp97@sakurapi.org>
Signed-off-by: Yuanpai Zhang <ssp97@sakurapi.org>
Signed-off-by: Chiyuki Akatsuki <thesnowfield@sakurapi.org>
---
 Documentation/devicetree/bindings/display/rockchip/rockchip-vop.yaml | 1 +
 1 file changed, 1 insertion(+)

diff --git a/Documentation/devicetree/bindings/display/rockchip/rockchip-vop.yaml b/Documentation/devicetree/bindings/display/rockchip/rockchip-vop.yaml
index fdf4b1109..5dab85fc8 100644
--- a/Documentation/devicetree/bindings/display/rockchip/rockchip-vop.yaml
+++ b/Documentation/devicetree/bindings/display/rockchip/rockchip-vop.yaml
@@ -26,6 +26,7 @@ properties:
       - rockchip,rk3188-vop
       - rockchip,rk3228-vop
       - rockchip,rk3288-vop
+      - rockchip,rk3308-vop
       - rockchip,rk3328-vop
       - rockchip,rk3366-vop
       - rockchip,rk3368-vop

-- 
2.47.3

