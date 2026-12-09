From: Roman Vivchar <rva333@protonmail.com>
Subject: [PATCH 0/2] iommu/mediatek: mt6797 support
Date: Thu, 10 Dec 2026 01:03:14 +0200
Message-Id: <20261210-6797-iommu-v1-0-773147f5c53d@protonmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ5AMBCF4avIrDVRoqOuIhbUYCRFWkQi7q7Yv
 ORbvP8CT47JQxld4Ohgz8scIOMIzNjMAwnugiFNUiXDCIUaBS/W7gKVzLoCW4M6h3BYHfV8frG
 q/u33diKzvQW47wfeDzUubgAAAA==
X-Change-ID: 20261202-6797-iommu-7613d87bc795
To: Yong Wu <yong.wu@mediatek.com>, "Joerg Roedel (AMD)" <joro@8bytes.org>, 
 Will Deacon <will@kernel.org>, Robin Murphy <robin.murphy@arm.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
Cc: iommu@lists.linux.dev, linux-mediatek@lists.infradead.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, Roman Vivchar <rva333@protonmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796857396; l=726;
 i=rva333@protonmail.com; s=20260510; h=from:subject:message-id;
 bh=fJZt26cTVXZCDkVXKwsYJDKq28hTsetKYiU7Gc0a3Rs=;
 b=NToItIvPDXLM8ht4C6sp1DoEs6/vr0pPzZc4ai7PRMoHPtFHvymk3rnOQMZi0xTnVTzIpPHZz
 YgNygclMWL6B9AIwbPGSJ1GKHdEEqHHbIehij/0g6EvT1KIoqtMBLNZ
X-Developer-Key: i=rva333@protonmail.com; a=ed25519;
 pk=zww/nWjBGoQ4POXCG0BV6fx2iuXK6jx77rsKPA5YK5Y=
X-Endpoint-Received: by B4 Relay for rva333@protonmail.com/20260510 with auth_id=777
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds support for the mt6797 IOMMU. It was tested with the
out-of-tree DRM and SMI patches on the Xiaomi Redmi Note 4 (MTK).

Signed-off-by: Roman Vivchar <rva333@protonmail.com>
---
Roman Vivchar (2):
      dt-bindings: iommu: mediatek,iommu: add mt6797
      iommu/mediatek: add mt6797 support

 .../devicetree/bindings/iommu/mediatek,iommu.yaml  |   3 +
 drivers/iommu/mtk_iommu.c                          |  14 +++
 .../memory/mediatek,mt6797-memory-port.h           | 103 +++++++++++++++++++++
 3 files changed, 120 insertions(+)
---
base-commit: 799dd936553182df5770dde7f38d94c8337df75a
change-id: 20261202-6797-iommu-7613d87bc795

Best regards,
--  
Roman Vivchar <rva333@protonmail.com>

