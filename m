From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Subject: [PATCH 0/4] mailbox: mtk-vcp-mailbox: Fixes for the SCP and VCP
 mailbox
Date: Sun, 13 Dec 2026 14:03:01 +0530
Message-Id: <20261213-aries-vcp-mbox-fixes-v1-0-1718fed60012@yahoo.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMSQqDQBAF0KtIrVOQ6kYRryIutP1qBRzoTkQQ7
 54yWT7+cFJCVCSqspMidk26LgZ5ZBSmdhnB2pvJPV0hTjy3d533sPHcrQcPehgLj7yXElJ6kE2
 3iF9gy7r5O326F8L7/qLr+gLx58hgeAAAAA==
X-Change-ID: 20261213-aries-vcp-mbox-fixes-63e5d18e183e
To: Jassi Brar <jassisinghbrar@gmail.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Jjian Zhou <jjian.zhou@mediatek.com>, Chen-Yu Tsai <wenst@chromium.org>
Cc: linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150781; l=1147;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=6jA/Uq1BoYwsyksWLZGBCRRnmxVMuXt8+1cVIC0W8Qo=;
 b=jkuW8/SKXfE6UxUDbreuZBZ6AxMD29vReNq0tl+TspzUEWeCMDGTAed5Lsedfw1O/BgM3Zvaj
 dbsRNy6K9TeCxdLhoam/a+1vNehUmtuZ87D81lu0GNWbPNptXlaZNIc
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Fixes found while using this mailbox for the SCP and VCP of the MediaTek
MT6983 (Dimensity 9000), on the OnePlus Pad: a lost interrupt race, a
bounds check mixing words and bytes, a TX done poll that spins, and an
interrupt delivered before any client is bound.

I used an LLM-based coding assistant to help write and split these
patches. I reviewed every change and tested them on the OnePlus Pad.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
Venkat Yadlapati (4):
      mailbox: mtk-vcp-mailbox: Clear the interrupt before delivering the message
      mailbox: mtk-vcp-mailbox: Fix the message bounds check
      mailbox: mtk-vcp-mailbox: Set the TX done poll period
      mailbox: mtk-vcp-mailbox: Enable the interrupt with the channel

 drivers/mailbox/mtk-vcp-mailbox.c       | 53 ++++++++++++++++++++++++---------
 include/linux/mailbox/mtk-vcp-mailbox.h |  4 +--
 2 files changed, 41 insertions(+), 16 deletions(-)
---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261213-aries-vcp-mbox-fixes-63e5d18e183e

Best regards,
--  
Venkat Yadlapati <venkat.yadlapati@yahoo.com>

