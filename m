From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Subject: [PATCH 0/4] iommu/mediatek: Add MT6983
Date: Sun, 13 Dec 2026 14:04:08 +0530
Message-Id: <20261213-aries-iommu-v1-0-707362ad3b10@yahoo.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqAIBCF4avErBNSQayrRAvLsSawQiuC6O5pL
 T94778hYiCM0BQ3BDwp0rok8LKAYTLLiIxsMohKKC64ZCbPGa3eH0xpXUluXG1dDemxBXR0fbW
 2+x2PfsZhzwl4nhes6X0xbwAAAA==
X-Change-ID: 20261213-aries-iommu-688031af9df9
To: Yong Wu <yong.wu@mediatek.com>, Krzysztof Kozlowski <krzk@kernel.org>, 
 Rob Herring <robh@kernel.org>, Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 "Joerg Roedel (AMD)" <joro@8bytes.org>, Will Deacon <will@kernel.org>, 
 Robin Murphy <robin.murphy@arm.com>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>
Cc: linux-mediatek@lists.infradead.org, linux-kernel@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 iommu@lists.linux.dev, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150849; l=1122;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=0m/QePkXUPLsPvrSBRUmrVI7XsNurFsuI3uUKvfGgh0=;
 b=YIV1u8DcaRRyrLwsgyF+CgnrYIboPGduupeFa18249BLKX8FxYSAlA6hcDzrTxANFfr364Md6
 SUX6ZbVzyabBVT4EmXC4N0y3CRr52NSa8v81IiNbSxA/t+2Vpw3V9Jh
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the SMI and the multimedia IOMMU of the MediaTek MT6983 (Dimensity
9000).

I used an LLM-based coding assistant to help write and split these
patches. I reviewed every change and tested them on the OnePlus Pad.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
Venkat Yadlapati (4):
      dt-bindings: memory: mediatek: smi: Add MT6983
      dt-bindings: iommu: mediatek: Add MT6983
      memory: mtk-smi: Add MT6983 support
      iommu/mediatek: Add MT6983 support

 .../devicetree/bindings/iommu/mediatek,iommu.yaml  |  24 +-
 .../memory-controllers/mediatek,smi-common.yaml    |  39 ++-
 .../memory-controllers/mediatek,smi-larb.yaml      |   1 +
 drivers/iommu/mtk_iommu.c                          | 295 +++++++++++++++++++--
 drivers/memory/mtk-smi.c                           |  30 +++
 .../memory/mediatek,mt6983-memory-port.h           |  12 +
 6 files changed, 378 insertions(+), 23 deletions(-)
---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261213-aries-iommu-688031af9df9

Best regards,
--  
Venkat Yadlapati <venkat.yadlapati@yahoo.com>

