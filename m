From: Roland Dreier <rolanddreier@rivian.com>
Date: Fri, 18 Dec 2026 18:37:19 +0000
Subject: [PATCH v3 2/3] dmaengine: dw-axi-dmac: Report failed transfers in
 the descriptor result
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-dw-axi-fixes-v3-2-0ef4bc58e0d7@rivian.com>
References: <20261218-dw-axi-fixes-v3-0-0ef4bc58e0d7@rivian.com>
In-Reply-To: <20261218-dw-axi-fixes-v3-0-0ef4bc58e0d7@rivian.com>
To: Eugeniy Paltsev <Eugeniy.Paltsev@synopsys.com>, 
 Vinod Koul <vkoul@kernel.org>, Frank Li <Frank.Li@kernel.org>
Cc: dmaengine@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Roland Dreier <rolanddreier@rivian.com>, Frank Li <Frank.Li@nxp.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797619052; l=1805;
 i=rolanddreier@rivian.com; s=20260814; h=from:subject:message-id;
 bh=YWLDmJF9I0dis8p+SwnFj8fh8isBXKTv/CY8kb0F/yw=;
 b=midJvHphIoD8LaFblPVXPrLFTspTs++eQeTlg2+cM/laTPayZFT03rE9ACWljWdNpDFZSuZsG
 G4MhX4u3j2aAt5hdGQ4K79HqSIj4DN++SLBJHY4Ra16+fm7s+6QIB+B
X-Developer-Key: i=rolanddreier@rivian.com; a=ed25519;
 pk=C7SBXsDIlarq7BpINqyDL67XV/AGNqNt09NCCpFcExk=
X-Endpoint-Received: by B4 Relay for rolanddreier@rivian.com/20260814 with auth_id=952
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

axi_chan_handle_err() completes the cookie without updating
vd->tx_result. A memcpy client gets DMA_TRANS_NOERROR even if a bus
error stopped the copy partway through, so a client has no way to
tell whether the whole buffer was copied.

Set the result for non-cyclic transfers:
 - DMA_TRANS_READ_FAILED for source decode or slave errors
 - DMA_TRANS_WRITE_FAILED for destination decode or slave errors
 - DMA_TRANS_ABORTED for everything else

Leave the result alone for cyclic transfers. Sashiko pointed out a
callback for an earlier period can still be reading vd->tx_result
after vchan_complete() drops vc->lock.

Signed-off-by: Roland Dreier <rolanddreier@rivian.com>
Reviewed-by: Frank Li <Frank.Li@nxp.com>
---
 drivers/dma/dw-axi-dmac/dw-axi-dmac-platform.c | 10 ++++++++++
 1 file changed, 10 insertions(+)

diff --git a/drivers/dma/dw-axi-dmac/dw-axi-dmac-platform.c b/drivers/dma/dw-axi-dmac/dw-axi-dmac-platform.c
index 0b27ad4798af..d59bebd36dae 100644
--- a/drivers/dma/dw-axi-dmac/dw-axi-dmac-platform.c
+++ b/drivers/dma/dw-axi-dmac/dw-axi-dmac-platform.c
@@ -1083,6 +1083,16 @@ static noinline void axi_chan_handle_err(struct axi_dma_chan *chan, u32 status)
 		axi_chan_name(chan), vd->tx.cookie, status);
 	axi_chan_list_dump_lli(chan, vd_to_axi_desc(vd));
 
+	/* A cyclic period callback may still be reading vd->tx_result. */
+	if (!chan->cyclic) {
+		if (status & (DWAXIDMAC_IRQ_SRC_DEC_ERR | DWAXIDMAC_IRQ_SRC_SLV_ERR))
+			vd->tx_result.result = DMA_TRANS_READ_FAILED;
+		else if (status & (DWAXIDMAC_IRQ_DST_DEC_ERR | DWAXIDMAC_IRQ_DST_SLV_ERR))
+			vd->tx_result.result = DMA_TRANS_WRITE_FAILED;
+		else
+			vd->tx_result.result = DMA_TRANS_ABORTED;
+	}
+
 	vchan_cookie_complete(vd);
 
 	/* Try to restart the controller */

-- 
2.54.0

