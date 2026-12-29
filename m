From: Yihuan Lai <ot_yihuan.lai@mediatek.com>
Date: Tue, 29 Dec 2026 15:02:01 +0800
Subject: [PATCH] drm/mediatek: dp: Handle AUX write status updates
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-aux-wsu-v1-1-ad6726f0d170@mediatek.com>
X-B4-Tracking: v=1; b=H4sIAOhaM2sC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIyNL3cTSCt3y4lJdU4tki9REk6QkI/MUJaDqgqLUtMwKsEnRsbW1ACr
 2iNpZAAAA
X-Change-ID: 20261229-aux-wsu-58c8ea4bb27d
To: Chun-Kuang Hu <chunkuang.hu@kernel.org>, 
 Philipp Zabel <p.zabel@pengutronix.de>
Cc: dri-devel@lists.freedesktop.org, linux-mediatek@lists.infradead.org, 
 Yihuan Lai <ot_yihuan.lai@mediatek.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798527757; l=3170;
 i=ot_yihuan.lai@mediatek.com; s=20261229; h=from:subject:message-id;
 bh=GDOYYL5dhcqZqo8sSoKpVliVOiCac+Ru4x5hj3HAt9A=;
 b=zyiU95XevdHVIl2f1WM6mdQuXWMCpc2Df56A1nQ1GLxWSOdS/S36J6YNHUuUHG0zJFGsQkMzI
 5SLIhcgkNtiCcIliH3vO0dFOGqS3W6+C9BHM5gt16Cz/khdu82ffTEc
X-Developer-Key: i=ot_yihuan.lai@mediatek.com; a=ed25519;
 pk=VvXJWG1cOgQZHjqoVSi6Lyg1324EFoUo03D3ntYAdOc=
X-Endpoint-Received: by B4 Relay for ot_yihuan.lai@mediatek.com/20261229 with auth_id=2034
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mtk_dp_aux_transfer() clears DP_AUX_I2C_WRITE_STATUS_UPDATE from
the request, so a write-status-update poll is sent as a plain I2C
write that re-sends the previous payload. It also treats only
AUX_RX_AUX_RECV_COMPLETE_IRQ (0x3640 bit 6) as transfer
completion and ignores the EDID (bit 5) and MCCS (bit 4)
receive-complete bits, so a reply that raises only those is never
seen as completion and the transfer times out.

Keep the WRITE_STATUS_UPDATE command as requested and send it as a
zero-length transfer: the TX FIFO stays empty and the existing
length-0 path sets AUX_NO_LENGTH in 0x362C. Accept AUX, EDID and
MCCS receive-complete as completion.

Fixes: f70ac097a2cf ("drm/mediatek: Add MT8195 Embedded DisplayPort driver")
Signed-off-by: Yihuan Lai <ot_yihuan.lai@mediatek.com>
---
 drivers/gpu/drm/mediatek/mtk_dp.c | 24 ++++++++++++++++++++++--
 1 file changed, 22 insertions(+), 2 deletions(-)

diff --git a/drivers/gpu/drm/mediatek/mtk_dp.c b/drivers/gpu/drm/mediatek/mtk_dp.c
index 5be69622242f..df7ad35a7c31 100644
--- a/drivers/gpu/drm/mediatek/mtk_dp.c
+++ b/drivers/gpu/drm/mediatek/mtk_dp.c
@@ -882,7 +882,9 @@ static int mtk_dp_aux_wait_for_completion(struct mtk_dp *mtk_dp, bool is_read)
 		}
 
 		aux_irq_status = mtk_dp_read(mtk_dp, MTK_DP_AUX_P0_3640);
-		if (aux_irq_status & AUX_RX_AUX_RECV_COMPLETE_IRQ_AUX_TX_P0)
+		if (aux_irq_status & (AUX_RX_AUX_RECV_COMPLETE_IRQ_AUX_TX_P0 |
+				      AUX_RX_EDID_RECV_COMPLETE_IRQ_AUX_TX_P0 |
+				      AUX_RX_MCCS_RECV_COMPLETE_IRQ_AUX_TX_P0))
 			return 0;
 
 		if (aux_irq_status & AUX_400US_TIMEOUT_IRQ_AUX_TX_P0)
@@ -2232,6 +2234,7 @@ static ssize_t mtk_dp_aux_transfer(struct drm_dp_aux *mtk_aux,
 {
 	struct mtk_dp *mtk_dp = container_of(mtk_aux, struct mtk_dp, aux);
 	bool is_read;
+	bool is_write_status_update = false;
 	u8 request;
 	size_t accessed_bytes = 0;
 	int ret;
@@ -2246,10 +2249,14 @@ static ssize_t mtk_dp_aux_transfer(struct drm_dp_aux *mtk_aux,
 	case DP_AUX_I2C_MOT:
 	case DP_AUX_I2C_WRITE:
 	case DP_AUX_NATIVE_WRITE:
+		request = msg->request;
+		is_read = false;
+		break;
 	case DP_AUX_I2C_WRITE_STATUS_UPDATE:
 	case DP_AUX_I2C_WRITE_STATUS_UPDATE | DP_AUX_I2C_MOT:
-		request = msg->request & ~DP_AUX_I2C_WRITE_STATUS_UPDATE;
+		request = msg->request;
 		is_read = false;
+		is_write_status_update = true;
 		break;
 	case DP_AUX_I2C_READ:
 	case DP_AUX_NATIVE_READ:
@@ -2264,6 +2271,19 @@ static ssize_t mtk_dp_aux_transfer(struct drm_dp_aux *mtk_aux,
 		goto err;
 	}
 
+	if (is_write_status_update) {
+		/* A write status update polls the previous write; it has no payload. */
+		ret = mtk_dp_aux_do_transfer(mtk_dp, false, request, msg->address,
+					     NULL, 0, &msg->reply);
+		if (ret) {
+			dev_info(mtk_dp->dev,
+				 "Failed to do AUX transfer: %d\n", ret);
+			goto err;
+		}
+
+		return msg->size;
+	}
+
 	do {
 		size_t to_access = min_t(size_t, DP_AUX_MAX_PAYLOAD_BYTES,
 					 msg->size - accessed_bytes);

---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261229-aux-wsu-58c8ea4bb27d

Best regards,
-- 
Yihuan Lai <ot_yihuan.lai@mediatek.com>

