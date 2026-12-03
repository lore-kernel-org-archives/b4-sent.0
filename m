From: Arun Iyengar <aiyengar1990@gmail.com>
Date: Thu, 03 Dec 2026 02:38:02 +0000
Subject: [PATCH v2 2/3] iommu/rockchip: Fix the poll period and timeout of
 FORCE_RESET
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-iommu-rockchip-faults-v2-2-40e11e3132ef@gmail.com>
References: <20261203-iommu-rockchip-faults-v2-0-40e11e3132ef@gmail.com>
In-Reply-To: <20261203-iommu-rockchip-faults-v2-0-40e11e3132ef@gmail.com>
To: "Joerg Roedel (AMD)" <joro@8bytes.org>, Will Deacon <will@kernel.org>, 
 Robin Murphy <robin.murphy@arm.com>, Heiko Stuebner <heiko@sntech.de>, 
 Jeffy Chen <jeffy.chen@rock-chips.com>, Tomasz Figa <tfiga@chromium.org>
Cc: Simon Xue <xxm@rock-chips.com>, iommu@lists.linux.dev, 
 linux-arm-kernel@lists.infradead.org, linux-rockchip@lists.infradead.org, 
 linux-kernel@vger.kernel.org, Arun Iyengar <aiyengar1990@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796265480; l=1162;
 i=aiyengar1990@gmail.com; s=20261110; h=from:subject:message-id;
 bh=Eir+xKSXf/1V7vrpxTRUFX+BQ9KwhboUp0ME+ssaoME=;
 b=MkST9KikDlI2EhqEXNVaqcr9ETLV0MPHcmNLwP75bmFt51Aqw9C7eu5tF+u7NwTJsIWMT/uhl
 relOEe21MjsBzI2iKuEQ/BE/4fHB7sJZIZSB86xmaE06Rt9R3aJHhod
X-Developer-Key: i=aiyengar1990@gmail.com; a=ed25519;
 pk=zXpRgUTrhaFe6jLyPqbBy3ccfkj04w0g2690Wv3mg+0=
X-Endpoint-Received: by B4 Relay for aiyengar1990@gmail.com/20261110 with auth_id=1480
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

rk_iommu_force_reset() passes the 100 ms timeout as the poll period and
the 1 ms poll timeout as the timeout. A reset that is not done at the
first read sleeps 25-100 ms, reads once more and gives up.

Poll every RK_MMU_POLL_PERIOD_US for up to RK_MMU_FORCE_RESET_TIMEOUT_US.

Fixes: 0416bf6479ac ("iommu/rockchip: Use iopoll helpers to wait for hardware")
Signed-off-by: Arun Iyengar <aiyengar1990@gmail.com>
---
 drivers/iommu/rockchip-iommu.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/drivers/iommu/rockchip-iommu.c b/drivers/iommu/rockchip-iommu.c
index 1509b4527be9..103e1f957260 100644
--- a/drivers/iommu/rockchip-iommu.c
+++ b/drivers/iommu/rockchip-iommu.c
@@ -536,8 +536,8 @@ static int rk_iommu_force_reset(struct rk_iommu *iommu)
 	rk_iommu_command(iommu, RK_MMU_CMD_FORCE_RESET);
 
 	ret = readx_poll_timeout(rk_iommu_is_reset_done, iommu, val,
-				 val, RK_MMU_FORCE_RESET_TIMEOUT_US,
-				 RK_MMU_POLL_TIMEOUT_US);
+				 val, RK_MMU_POLL_PERIOD_US,
+				 RK_MMU_FORCE_RESET_TIMEOUT_US);
 	if (ret) {
 		dev_err(iommu->dev, "FORCE_RESET command timed out\n");
 		return ret;

-- 
2.55.0

