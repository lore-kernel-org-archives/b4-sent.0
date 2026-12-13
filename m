From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:03:03 +0530
Subject: [PATCH 2/4] mailbox: mtk-vcp-mailbox: Fix the message bounds check
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-vcp-mbox-fixes-v1-2-1718fed60012@yahoo.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150781; l=2541;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=FdVJUvvfI3dyFeaJQ8XCqL+cmzBl5eKi4IcPMT6HK8E=;
 b=haczwWDdXtMAyDEgrFZy9osbtLt1hdxpBS+awTJcop/TLUhoqi4i5LE13Fov1qd9HQFx8uJeO
 ZdZNFh6l/45Bi64P24uXhmq34W7TLdwxHlKxPmEGDxokrVxQ+WwyDlp
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The length of a message is in 32 bit words, and its slot offset in
bytes, but the bounds check adds them up as if they were in the same
unit: a message can overflow the slot. The interrupt index isn't
checked either.

Check the offset, the length in bytes and the index, and document the
units.

Fixes: b562abd95672 ("mailbox: mediatek: Add mtk-vcp-mailbox driver")
Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 drivers/mailbox/mtk-vcp-mailbox.c       | 10 +++++-----
 include/linux/mailbox/mtk-vcp-mailbox.h |  4 ++--
 2 files changed, 7 insertions(+), 7 deletions(-)

diff --git a/drivers/mailbox/mtk-vcp-mailbox.c b/drivers/mailbox/mtk-vcp-mailbox.c
index 0732767b906b..e4f40c963384 100644
--- a/drivers/mailbox/mtk-vcp-mailbox.c
+++ b/drivers/mailbox/mtk-vcp-mailbox.c
@@ -66,10 +66,12 @@ static int mtk_vcp_mbox_send_data(struct mbox_chan *chan, void *data)
 	struct mtk_ipi_info *ipi_info = data;
 	u32 status;
 
-	if (!ipi_info->msg) {
-		dev_err(priv->dev, "msg buffer is NULL.\n");
+	if (!ipi_info || !ipi_info->msg || ipi_info->index >= 32 ||
+	    !IS_ALIGNED(ipi_info->slot_ofs, sizeof(u32)) ||
+	    ipi_info->slot_ofs > MTK_VCP_MBOX_SLOT_MAX_SIZE ||
+	    ipi_info->len >
+	    (MTK_VCP_MBOX_SLOT_MAX_SIZE - ipi_info->slot_ofs) / sizeof(u32))
 		return -EINVAL;
-	}
 
 	status = readl(priv->base + priv->cfg->set_in);
 	if (status & BIT(ipi_info->index)) {
@@ -77,8 +79,6 @@ static int mtk_vcp_mbox_send_data(struct mbox_chan *chan, void *data)
 		return -EBUSY;
 	}
 
-	if (ipi_info->slot_ofs + ipi_info->len > MTK_VCP_MBOX_SLOT_MAX_SIZE)
-		return -EINVAL;
 	__iowrite32_copy(priv->base + ipi_info->slot_ofs, ipi_info->msg,
 			 ipi_info->len);
 
diff --git a/include/linux/mailbox/mtk-vcp-mailbox.h b/include/linux/mailbox/mtk-vcp-mailbox.h
index 16e59d6780a7..8366b47a30ef 100644
--- a/include/linux/mailbox/mtk-vcp-mailbox.h
+++ b/include/linux/mailbox/mtk-vcp-mailbox.h
@@ -11,11 +11,11 @@
 /**
  * struct mtk_ipi_info - mailbox message info for mtk-vcp-mailbox
  * @msg: The share buffer between IPC and mailbox driver
- * @len: Message length
+ * @len: Message length in 32-bit words.
  * @id: This is for identification purposes and not actually used
  *	by the mailbox hardware.
  * @index: The signal number of the mailbox message.
- * @slot_ofs: Data slot offset.
+ * @slot_ofs: Data slot offset in bytes.
  * @irq_status: Captures incoming signals for the RX path.
  *
  * It is used between IPC with mailbox driver.

-- 
2.56.1

