From: Chiyuki Akatsuki <thesnowfield@sakurapi.org>
Subject: [PATCH 0/3] Add Rockchip RK3308 VOP and RGB LCDC display support
Date: Sun, 06 Dec 2026 19:17:09 +0800
Message-Id: <20261206-b4-rk3308-vop-v1-0-f686c327e0e7@sakurapi.org>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIADZEFWsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIwMz3SQT3aJsY2MDC92y/ALdZEsjA9OkNMNUI0sTJaCegqLUtMwKsHn
 RsRB+cWlSVmpyCcgQpdpaAE3MmCdxAAAA
X-Change-ID: 20261206-b4-rk3308-vop-c9205bf1e294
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1143;
 i=thesnowfield@sakurapi.org; h=from:subject:message-id;
 bh=m5xpNu1aVixnJtFJpBiBIrmFBjTjn2WaTCXnQPHylSk=;
 b=owEBbQKS/ZANAwAKAf0QWRfOSKdCAcsmYgBrFUQ2XjtHerYmB2wzB0BqwchqBvDw6xL77QGs5
 iwceMVULwqJAjMEAAEKAB0WIQTMQFercuRbcSOsU3v9EFkXzkinQgUCaxVENgAKCRD9EFkXzkin
 QssWEACDdlFXAaqyjyx0IjyW+QHZwP4Xxwyycc+Y/WsJk69LgfvGYPQuqbAj50+DOUX3dqowo7A
 bPl/haJoczKPtPv6RpB/l2TEUVYwyO1toJJIUFRnJJPvqYGWbJIo4vX4fh8LImb3DA1RuYI9/09
 0dW8NxE1kmcDUYIR2I7BAJowfvJWXdqAOSGiAPDhhebQAxY4ivP4cza9YsinnrYcy5AyTfy9Y5j
 kfJ1JsxGsYSTQMBq/yovarbD6e/nVTo9f9iFq6GEVEkx2Z+IUTLto9EjM3baG+ejnYP/Scszwc2
 nlPWOdI3M5iARaKLKtK6kh7vLuK52mZfkIAUHBo+9WGch9vwNOdcALJO1juhuF8GaPetWChqh/R
 QTZuLEr2Sj/iiXjqDFk+gl55zQTepvYs6zy698aqYo6463Plk2Q6NCwyxcvSFIY6hrkBrMOD0Dq
 BOPFuBixR+LJowqi1eJvtAj9rSk9dOo1nasdqVvyP+QN9QHAOtrI1iuGOh0VhwtsjopU+U432aL
 QnSCgHf9kCwDQON0DAqHdAexNw97Dkzv0wiUXYMe49z/7vBgVFUI597HgmM8y7nVfVZ+kOmzGzX
 PcaBJhp/YJuRtg3h7OYRT9my5XQ+c1sf7IqQhvXUO+HWCnHnnWy7JIt6hmuhgkYUDpM9UP54+C0
 M0neC7RUbWAHaMQ==
X-Developer-Key: i=thesnowfield@sakurapi.org; a=openpgp;
 fpr=CC4057AB72E45B7123AC537BFD105917CE48A742
X-Endpoint-Received: by B4 Relay for thesnowfield@sakurapi.org/default with auth_id=1762
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds Video Output Processor (VOP) and internal RGB LCDC display
support for the Rockchip RK3308 SoC:

- Patch 1 adds the "rockchip,rk3308-vop" compatible to the rockchip-vop
  devicetree binding.
- Patch 2 adds RK3308 VOP support to the drm/rockchip VOP driver, reusing
  the shared VOP 2.x (PX30) register and plane definitions.
- Patch 3 adds the display-subsystem, VOP controller, and LCDC RGB pinmux
  nodes to rk3308.dtsi.

Signed-off-by: Chiyuki Akatsuki <thesnowfield@sakurapi.org>

---
Chiyuki Akatsuki (3):
      dt-bindings: display: rockchip-vop: Add RK3308 support
      drm/rockchip: vop: Add support for RK3308
      arm64: dts: rockchip: Add VOP and LCDC pinctrl to RK3308

 .../bindings/display/rockchip/rockchip-vop.yaml    |   1 +
 arch/arm64/boot/dts/rockchip/rk3308.dtsi           | 102 +++++++++++++++++++++
 drivers/gpu/drm/rockchip/rockchip_vop_reg.c        |  40 ++++++++
 3 files changed, 143 insertions(+)
---
base-commit: 29beb21c21ada7207692b2d69fc58dcd15dab6e9
change-id: 20261206-b4-rk3308-vop-c9205bf1e294

Best regards,
--  
Chiyuki Akatsuki <thesnowfield@sakurapi.org>

