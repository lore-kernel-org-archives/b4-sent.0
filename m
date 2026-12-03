From: Cunhao Lu <1579567540@qq.com>
Date: Thu, 03 Dec 2026 11:07:26 +0800
Subject: [PATCH v2] dt-bindings: i2c: rk3x: Add RK3572
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-add-board-ok3572-c-i2c-v2-1-507083440946@qq.com>
X-B4-Tracking: v=1; b=H4sIAO3cEGsC/22NQQ6CMBBFr0Jm7ZjONKC48h6GRWkHqUYqLRIN4
 e4Cbl2+5P/3JkgSvSQ4ZRNEGX3yoVuAdxnY1nRXQe8WBlZcECuNxjmsg4kOw13nB0aLni3qkqj
 IbWlKMrCcn1Ea/97El+rH6VXfxA6rbV20Pg0hfrbySOvuF1HM/yIjoUJVq8Ydc6NJ5Nz3exseU
 M3z/AWoYszoxwAAAA==
X-Change-ID: 20261203-add-board-ok3572-c-i2c-391165c9a91a
To: Heiko Stuebner <heiko@sntech.de>, Andi Shyti <andi.shyti@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-kernel@lists.infradead.org, 
 linux-rockchip@lists.infradead.org, linux-i2c@vger.kernel.org, 
 devicetree@vger.kernel.org, Cunhao Lu <1579567540@qq.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796267248; l=1408;
 i=1579567540@qq.com; s=20261015; h=from:subject:message-id;
 bh=66i7jWqUxDJQ+rCKQVUr0J9nhCAAFfZJFLyWVxDXe3g=;
 b=uB67eWLP1RcWlS9kgE1+wA1OvtdNraHmwOXiEqb+UJI+ycmk7AeZM2p4g5a0p4JbzqgOT1Ndi
 y+F4mYqPhPPBPWocBoZbVR3BSfYTtRZt3jNDandwYNB1Zp4ua0rtO8d
X-Developer-Key: i=1579567540@qq.com; a=ed25519;
 pk=sUTWrzlIwT4C7ctjNfVZAzzg0G7QUn2XxRGpYsw4RtM=
X-Endpoint-Received: by B4 Relay for 1579567540@qq.com/20261015 with auth_id=1177
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the RK3572 I2C compatible using the RK3399 fallback.

Signed-off-by: Cunhao Lu <1579567540@qq.com>
Acked-by: Andi Shyti <andi.shyti@kernel.org>
Acked-by: Rob Herring (Arm) <robh@kernel.org>
---
This is one of the subsystem submissions for RK3572 support.

This patch documents the RK3572 I2C controller compatible with
rockchip,rk3399-i2c as its fallback in Devicetree.
---
Changes in v2:
- Split the original RK3572 support series by subsystem.
- Link to v1:
  https://patch.msgid.link/20261022-add-board-ok3572-c-v1-0-0b0fd85a31ee@qq.com
---
 Documentation/devicetree/bindings/i2c/i2c-rk3x.yaml | 1 +
 1 file changed, 1 insertion(+)

diff --git a/Documentation/devicetree/bindings/i2c/i2c-rk3x.yaml b/Documentation/devicetree/bindings/i2c/i2c-rk3x.yaml
index 91805fe8f393..bec2b9cfdd11 100644
--- a/Documentation/devicetree/bindings/i2c/i2c-rk3x.yaml
+++ b/Documentation/devicetree/bindings/i2c/i2c-rk3x.yaml
@@ -41,6 +41,7 @@ properties:
               - rockchip,rk3528-i2c
               - rockchip,rk3562-i2c
               - rockchip,rk3568-i2c
+              - rockchip,rk3572-i2c
               - rockchip,rk3576-i2c
               - rockchip,rk3588-i2c
               - rockchip,rv1126-i2c

---
base-commit: 289279370eae1cc84a77c2fd508482b09f17b480
change-id: 20261203-add-board-ok3572-c-i2c-391165c9a91a

Best regards,
--  
Cunhao Lu <1579567540@qq.com>

