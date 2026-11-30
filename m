From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 02:55:28 +0400
Subject: [PATCH] dmaengine: mediatek: mtk-uart-apdma: Fix runtime PM usage
 count
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-c03-v1-1-1db0d74a538c@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ5AMBCF4avIrDXREsJVxGJag7FAOoikcXfF8
 kv+9wIIeSaBJgng6WThdYnQaQJuwmUkxX00mMyUWptaidmUy3KFWFFhrS4Ra4j15mng63tqu99
 y2Jnc/s7hvh9ChVSGawAAAA==
X-Change-ID: 20261129-s2p-c03-aa7e4bb16aa9
To: Sean Wang <sean.wang@mediatek.com>, Vinod Koul <vkoul@kernel.org>, 
 Frank Li <Frank.Li@kernel.org>, Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 zhangqilong <zhangqilong3@huawei.com>
Cc: dmaengine@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796079331; l=2187;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=V1v0Wvg2hl412+YsoLvVLjmWRkCOa6Eb98LPX1NvGfk=;
 b=JcE0LXxVZlDQGgAWq1/pVynHmrKhAdtx14MwFkW4fknoWr1jVSWLyXLm2N8ShM8vF+aC3kUB7
 dBbvu0ZBVV8C5OYOyrYXPcjTBn0TAc6AW8G9yPB3XXc3ksYme3mxchu
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit 545b2baac89b ("dmaengine: mediatek:Fix PM usage reference leak
of mtk_uart_apdma_alloc_chan_resources") switched
mtk_uart_apdma_alloc_chan_resources() to pm_runtime_resume_and_get()
and added an err_pm label. It left two problems behind.

The pm_runtime_put_noidle() on the resume error path was kept, but
pm_runtime_resume_and_get() already drops the usage count when it
fails, so the count is dropped twice.

The success path falls through into err_pm, so the function drops the
reference it has just taken. mtk_uart_apdma_free_chan_resources() then
calls pm_runtime_put_sync() on a count that is already zero.

Return the error directly when the resume fails, and return 0 before
err_pm on success.

Fixes: 545b2baac89b ("dmaengine: mediatek:Fix PM usage reference leak of mtk_uart_apdma_alloc_chan_resources")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
Found by checks derived from the spec2patch kernel API specifications,
with the help of an AI coding assistant (Claude); I reviewed the
analysis and the fix.
---
 drivers/dma/mediatek/mtk-uart-apdma.c | 6 +++---
 1 file changed, 3 insertions(+), 3 deletions(-)

diff --git a/drivers/dma/mediatek/mtk-uart-apdma.c b/drivers/dma/mediatek/mtk-uart-apdma.c
index bf242c4c262f..d59a07ab1aae 100644
--- a/drivers/dma/mediatek/mtk-uart-apdma.c
+++ b/drivers/dma/mediatek/mtk-uart-apdma.c
@@ -274,10 +274,8 @@ static int mtk_uart_apdma_alloc_chan_resources(struct dma_chan *chan)
 	int ret;
 
 	ret = pm_runtime_resume_and_get(mtkd->ddev.dev);
-	if (ret < 0) {
-		pm_runtime_put_noidle(chan->device->dev);
+	if (ret < 0)
 		return ret;
-	}
 
 	mtk_uart_apdma_write(c, VFF_ADDR, 0);
 	mtk_uart_apdma_write(c, VFF_THRE, 0);
@@ -300,6 +298,8 @@ static int mtk_uart_apdma_alloc_chan_resources(struct dma_chan *chan)
 	if (mtkd->support_ext_addr)
 		mtk_uart_apdma_write(c, VFF_ADDR2, VFF_ADDR2_CLR_B);
 
+	return 0;
+
 err_pm:
 	pm_runtime_put_noidle(mtkd->ddev.dev);
 	return ret;

---
base-commit: 25faec9ce61c01fb45abf812a222c5b43c3cd5c5
change-id: 20261129-s2p-c03-aa7e4bb16aa9

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

