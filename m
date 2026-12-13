From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:03:04 +0530
Subject: [PATCH 3/4] mailbox: mtk-vcp-mailbox: Set the TX done poll period
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-vcp-mbox-fixes-v1-3-1718fed60012@yahoo.com>
References: <20261213-aries-vcp-mbox-fixes-v1-0-1718fed60012@yahoo.com>
In-Reply-To: <20261213-aries-vcp-mbox-fixes-v1-0-1718fed60012@yahoo.com>
To: Jassi Brar <jassisinghbrar@gmail.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Jjian Zhou <jjian.zhou@mediatek.com>, Chen-Yu Tsai <wenst@chromium.org>
Cc: linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150781; l=941;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=VcKroptovzFmhuNK1RquRTOs36TZZkrrYVYGsn2PUBM=;
 b=BO2NA8bm1PFBkYWWkGPZ5+fqSOJ1OPucA3wGsCLh+hvqb9deTb576hroEAH+1d2CRI3LZzWLl
 /LxzC5yRwcdDFfTgDqv3p+oJHRXL2uJEXCGWEgYOcNZ9dkKzZX05hLi
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The controller polls for TX done, but leaves the poll period at 0: the
poll timer of the mailbox core then fires again with no delay, spinning
until the message is consumed. Poll every millisecond.

Fixes: b562abd95672 ("mailbox: mediatek: Add mtk-vcp-mailbox driver")
Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 drivers/mailbox/mtk-vcp-mailbox.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/drivers/mailbox/mtk-vcp-mailbox.c b/drivers/mailbox/mtk-vcp-mailbox.c
index e4f40c963384..8c04b36aba98 100644
--- a/drivers/mailbox/mtk-vcp-mailbox.c
+++ b/drivers/mailbox/mtk-vcp-mailbox.c
@@ -118,6 +118,7 @@ static int mtk_vcp_mbox_probe(struct platform_device *pdev)
 	mbox->ops = &mtk_vcp_mbox_chan_ops;
 	mbox->txdone_irq = false;
 	mbox->txdone_poll = true;
+	mbox->txpoll_period = 1;
 	mbox->of_xlate = mtk_vcp_mbox_xlate;
 	mbox->num_chans = 1;
 	mbox->chans = &priv->chans;

-- 
2.56.1

