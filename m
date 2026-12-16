From: Cunhao Lu <1579567540@qq.com>
Date: Wed, 16 Dec 2026 05:24:29 +0000
Subject: [PATCH v2] dt-bindings: mmc: rockchip: Add RK3572 controllers
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-add-board-ok3572-c-mmc-v2-1-073d367b09f7@qq.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/22Nyw6CMBBFf4XM2jHtNKC48j8Mi9JOpRqotEg0h
 H+Xx9blSe49Z4LE0XOCSzZB5NEnH7oF6JCBaXR3Z/R2YSBBhSRZoLYW66CjxfBU+YnQYNsaLFW
 hpXOuVMLAcn5Fdv6ziW/VzuldP9gMq21dND4NIX638ijX3R4RRP8io0SBohbOnnOtJPO1748mt
 FDN8/wDp4/c+8cAAAA=
X-Change-ID: 20261216-add-board-ok3572-c-mmc-936a1fff930c
To: Ulf Hansson <ulfh@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Heiko Stuebner <heiko@sntech.de>, 
 Jisheng Zhang <jszhang@kernel.org>
Cc: linux-mmc@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-rockchip@lists.infradead.org, 
 linux-kernel@vger.kernel.org, Cunhao Lu <1579567540@qq.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797398683; l=2001;
 i=1579567540@qq.com; s=20261015; h=from:subject:message-id;
 bh=iC8z2F9R8k7ZcdOqr49+ptJeqSv5NS/8zK6mZh8M7sU=;
 b=vCJRRpz+60mAT6AFVM4o2vs/Ru2xDgHGmES/5fr+o/41emirb4YET52jnGZqehdmIval2rLTj
 y3Sq//Vo9JUD7+/hMHirF7xtJpNI3ORBfVdhKk5RD8vlCRsCnVOGnfl
X-Developer-Key: i=1579567540@qq.com; a=ed25519;
 pk=sUTWrzlIwT4C7ctjNfVZAzzg0G7QUn2XxRGpYsw4RtM=
X-Endpoint-Received: by B4 Relay for 1579567540@qq.com/20261015 with auth_id=1177
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the RK3572 SD and eMMC compatibles using the RK3576 fallbacks.

Signed-off-by: Cunhao Lu <1579567540@qq.com>
Acked-by: Rob Herring (Arm) <robh@kernel.org>
---
This is one of the subsystem submissions for RK3572 support.
---
Changes in v2:
- Split the original RK3572 support series by subsystem.
- Link to v1: https://patch.msgid.link/20261022-add-board-ok3572-c-v1-0-0b0fd85a31ee@qq.com
---
Raw dmesg: see the v1 cover letter.
---
 Documentation/devicetree/bindings/mmc/rockchip-dw-mshc.yaml   | 1 +
 Documentation/devicetree/bindings/mmc/snps,dwcmshc-sdhci.yaml | 3 +++
 2 files changed, 4 insertions(+)

diff --git a/Documentation/devicetree/bindings/mmc/rockchip-dw-mshc.yaml b/Documentation/devicetree/bindings/mmc/rockchip-dw-mshc.yaml
index 21ecfaa454f4..08db29af3e96 100644
--- a/Documentation/devicetree/bindings/mmc/rockchip-dw-mshc.yaml
+++ b/Documentation/devicetree/bindings/mmc/rockchip-dw-mshc.yaml
@@ -50,6 +50,7 @@ properties:
       # for Rockchip RK3576 with phase tuning inside the controller
       - items:
           - enum:
+              - rockchip,rk3572-dw-mshc
               - rockchip,rv1103b-dw-mshc
           - const: rockchip,rk3576-dw-mshc
       - const: rockchip,rk3576-dw-mshc
diff --git a/Documentation/devicetree/bindings/mmc/snps,dwcmshc-sdhci.yaml b/Documentation/devicetree/bindings/mmc/snps,dwcmshc-sdhci.yaml
index b5cdcc6e8f38..cd0a68d3c0f9 100644
--- a/Documentation/devicetree/bindings/mmc/snps,dwcmshc-sdhci.yaml
+++ b/Documentation/devicetree/bindings/mmc/snps,dwcmshc-sdhci.yaml
@@ -13,6 +13,9 @@ maintainers:
 properties:
   compatible:
     oneOf:
+      - items:
+          - const: rockchip,rk3572-dwcmshc
+          - const: rockchip,rk3576-dwcmshc
       - items:
           - enum:
               - rockchip,rk3528-dwcmshc

---
base-commit: c688a972baa90e00b3a1d0a58433cda484c885a9
change-id: 20261216-add-board-ok3572-c-mmc-936a1fff930c

Best regards,
--  
Cunhao Lu <1579567540@qq.com>

