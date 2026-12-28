From: Christopher Griffin <christophergriffin05@gmail.com>
Date: Mon, 28 Dec 2026 09:47:30 -0600
Subject: [PATCH 2/3] dt-bindings: mtd: partitions: qcom,smem-part: V4
 tables hold 80 entries
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261228-mtd-qcomsmem-80-v1-2-2c7aaee8ff16@gmail.com>
References: <20261228-mtd-qcomsmem-80-v1-0-2c7aaee8ff16@gmail.com>
In-Reply-To: <20261228-mtd-qcomsmem-80-v1-0-2c7aaee8ff16@gmail.com>
To: Miquel Raynal <miquel.raynal@bootlin.com>, 
 Richard Weinberger <richard@nod.at>, Vignesh Raghavendra <vigneshr@ti.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Manivannan Sadhasivam <mani@kernel.org>, linux-mtd@lists.infradead.org, 
 devicetree@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, 
 Christopher Griffin <christophergriffin05@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798472848; l=1166;
 i=christophergriffin05@gmail.com; s=20261024; h=from:subject:message-id;
 bh=zsbXkilMhdoQ5ZOeX5gEHsor5f0X7UYXpbYVzEpby1s=;
 b=fpy+1guAsrW/ijNXNKv6kuixoiQ0Z0VClU37damEXGYETuFU+2PtmuSYv0Bfluaw/id3X+xYF
 K6xNTH/pxEvAUyhmQ9hz19Sbg+3Uq3kFAgqhtBkzl2W5W5i/kJWXQ2W
X-Developer-Key: i=christophergriffin05@gmail.com; a=ed25519;
 pk=oa9tkTNpiGoFWdGvpDHXLSobApmsh9BfrJRJrRJAvWA=
X-Endpoint-Received: by B4 Relay for christophergriffin05@gmail.com/20261024 with auth_id=1309
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Version 4 of the partition table is not limited to 48 partitions: the
downstream NAND driver for the SDX75 accepts up to 80 in a version 4
table, and the Inseego FX4200, a router with this SoC family, has 56.
Correct the description.

Signed-off-by: Christopher Griffin <christophergriffin05@gmail.com>
---
 Documentation/devicetree/bindings/mtd/partitions/qcom,smem-part.yaml | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/Documentation/devicetree/bindings/mtd/partitions/qcom,smem-part.yaml b/Documentation/devicetree/bindings/mtd/partitions/qcom,smem-part.yaml
index 1c2b4e780..9a0d38213 100644
--- a/Documentation/devicetree/bindings/mtd/partitions/qcom,smem-part.yaml
+++ b/Documentation/devicetree/bindings/mtd/partitions/qcom,smem-part.yaml
@@ -13,7 +13,7 @@ description: |
   The Qualcomm SoCs supporting the NAND controller interface features a Shared
   Memory (SMEM) based partition table scheme. The maximum partitions supported
   varies between partition table revisions. V3 supports maximum 16 partitions
-  and V4 supports 48 partitions.
+  and V4 supports 80 partitions.
 
 select: false
 

-- 
2.43.0

