From: Arun Iyengar <aiyengar1990@gmail.com>
Date: Sun, 06 Dec 2026 01:17:51 +0000
Subject: [PATCH v3 1/4] iommu/rockchip: Fail probe if an MMU bank cannot be
 mapped
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-iommu-rockchip-faults-v3-1-c74f38a3b6eb@gmail.com>
References: <20261206-iommu-rockchip-faults-v3-0-c74f38a3b6eb@gmail.com>
In-Reply-To: <20261206-iommu-rockchip-faults-v3-0-c74f38a3b6eb@gmail.com>
To: "Joerg Roedel (AMD)" <joro@8bytes.org>, Will Deacon <will@kernel.org>, 
 Robin Murphy <robin.murphy@arm.com>, Heiko Stuebner <heiko@sntech.de>, 
 Jeffy Chen <jeffy.chen@rock-chips.com>, Tomasz Figa <tfiga@chromium.org>
Cc: Simon Xue <xxm@rock-chips.com>, iommu@lists.linux.dev, 
 linux-arm-kernel@lists.infradead.org, linux-rockchip@lists.infradead.org, 
 linux-kernel@vger.kernel.org, Arun Iyengar <aiyengar1990@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796519871; l=1063;
 i=aiyengar1990@gmail.com; s=20261110; h=from:subject:message-id;
 bh=B1piyHF0Y3cAOPBuA2H/nMbUGdu+RaHgAOaYnKdddyM=;
 b=woH/XLkIszwCrjjVD8aSQHKR2sThbefR9RB0HpeJJc/wJ4M8A1sY0Uqo9aonHVbhOrcd8oli2
 5le6GhTfU3nCGTJtSzG3grXtyElq2f8OaQUYNdj6l8zjCIgBW8ZBtQ6
X-Developer-Key: i=aiyengar1990@gmail.com; a=ed25519;
 pk=zXpRgUTrhaFe6jLyPqbBy3ccfkj04w0g2690Wv3mg+0=
X-Endpoint-Received: by B4 Relay for aiyengar1990@gmail.com/20261110 with auth_id=1480
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If a bank other than the last fails to map, its ERR_PTR stays in
bases[] below num_mmu, and the first attach or interrupt reads a
register through it and oopses. If the last bank fails, the IOMMU
runs without it. Fail probe in both cases.

No IOMMU node in the mainline Rockchip DTs has a reg that overlaps
another node.

Fixes: cd6438c5f844 ("iommu/rockchip: Reconstruct to support multi slaves")
Signed-off-by: Arun Iyengar <aiyengar1990@gmail.com>
---
 drivers/iommu/rockchip-iommu.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/iommu/rockchip-iommu.c b/drivers/iommu/rockchip-iommu.c
index 45d78fca6758..c9e1183daa5f 100644
--- a/drivers/iommu/rockchip-iommu.c
+++ b/drivers/iommu/rockchip-iommu.c
@@ -1266,7 +1266,7 @@ static int rk_iommu_probe(struct platform_device *pdev)
 			continue;
 		iommu->bases[i] = devm_ioremap_resource(&pdev->dev, res);
 		if (IS_ERR(iommu->bases[i]))
-			continue;
+			return PTR_ERR(iommu->bases[i]);
 		iommu->num_mmu++;
 	}
 	if (iommu->num_mmu == 0)

-- 
2.55.0

