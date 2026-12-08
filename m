From: Haipeng Lin <jimmie.lin@gmail.com>
Date: Tue, 08 Dec 2026 01:16:18 -0500
Subject: [PATCH] spmi: mtk-pmif: Fix SID bank calculation in RCS interrupt
 handler
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-up-spmi-mtk-pmif-rcs-bank-v1-1-0ff46b780a18@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x2Myw5AMBAAf0X2bBNar/gVcaC2bEQ1XUQi/l3jN
 JnDzANCgUmgTR4IdLHw7qLkaQJmGdxMyFN0UJmqcpU1eHoUvzFux4qRFoMRHAe3oi5tTXoqamU
 aiL0PZPn+313/vh8ASdYDawAAAA==
X-Change-ID: 20261208-up-spmi-mtk-pmif-rcs-bank-35f7e3d472c8
To: Stephen Boyd <sboyd@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 =?utf-8?q?N=C3=ADcolas_F=2E_R=2E_A=2E_Prado?= <nfraprado@collabora.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, Haipeng Lin <jimmie.lin@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796710589; l=2383;
 i=jimmie.lin@gmail.com; s=20261011; h=from:subject:message-id;
 bh=B52JKuoLq+VQOkmFmC3YJ8crn7vSrb7zn1P9JMM2O9A=;
 b=ax76Xzu88PyOE3i2fNi48jAglb0IifDOLuc+wLmd2SLJitbaUC7SGmAn6h4yBzHrXaq7c8Kx5
 pjSO7b4WhdBBdOnG0NY3nw8LW2ylpJMdxbZK2xhDl1KG5ABo1HAWCs3
X-Developer-Key: i=jimmie.lin@gmail.com; a=ed25519;
 pk=3KDRF1RQ/9A7ZUVTdRVEZnVrGltdmq1bRocsOYeXezI=
X-Endpoint-Received: by B4 Relay for jimmie.lin@gmail.com/20261011 with auth_id=1164
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Each SPMI_SLV_x_y_EINT register holds four 8-bit slave status fields.
The clearing mask and mtk_spmi_rcs_irq_eoi() use an 8-bit stride but
mtk_spmi_handle_chained_irq() divides the first set bit's position by 7
instead of 8.

Divide by 8 so the calculated SID matches the status field and each
iteration clears the selected bit.

Fixes: ab1b3469fc28 ("spmi: mtk-pmif: Implement Request Capable Slave (RCS) interrupt")
Signed-off-by: Haipeng Lin <jimmie.lin@gmail.com>
---
Hi,

While bringing up mainline I found what seems to be an arithmetic bug
that could lead to a lockup. I was able to observe a hardware scenario
that could trigger this but I'm not far enough on the mainline kernel
to test a fix, so this was done by capturing with the vendor driver.

Checked on a Motorola G Power 2026 MT6835/Dimensity 6300 with the
vendor SPMI driver on 5.15.189 Android kernel.

An isolated rwmmio_post_read trace on the RCS IRQ thread during wired
headset insertion and removal captured six reads of
SPMI_SLV_7_4_EINT = 0x00000080 (bit 7, SID 4, ACCDET IRQs 129/130)

dmesg excerpt:
[  269.764326] spmi spmi-0: hwirq=4, sta=0x80
[  269.764450] mtk-spmi-pmic 0-04: top_irq_sts:0x80
[  269.764497] mtk-spmi-pmic 0-04: [77]Reg[0x2323]=0x2,hwirq=129
[  269.764843] Accdet EINTx support,MODE_1 regs:
[  269.765220] accdet MICROPHONE(4-pole) PlugIn

Using the mainline /7 arithmetic the 0x80 samples wouldn't terminate.
With /8 the captured register values would be consumed on iteration.

LLM assisted with captures on the vendor / Android kernel.

Not runtime tested on mainline.

Based on v7.4-rc1.

Thanks,
---
 drivers/spmi/spmi-mtk-pmif.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/spmi/spmi-mtk-pmif.c b/drivers/spmi/spmi-mtk-pmif.c
index 833c2b30d09f..ef3cf4e045ad 100644
--- a/drivers/spmi/spmi-mtk-pmif.c
+++ b/drivers/spmi/spmi-mtk-pmif.c
@@ -513,7 +513,7 @@ static void mtk_spmi_handle_chained_irq(struct irq_desc *desc)
 
 		while (val) {
 			u8 bit = __ffs(val);
-			u8 bank = bit / 7;
+			u8 bank = bit / 8;
 			u8 sid = ((i - SPMI_SLV_3_0_EINT) * 4) + bank;
 
 			val &= ~(PMIF_RCS_IRQ_MASK << (8 * bank));

---
base-commit: 6628e7d4c6b25c8d18f1345e3a20d21829aae7e4
change-id: 20261208-up-spmi-mtk-pmif-rcs-bank-35f7e3d472c8

Best regards,
-- 
Haipeng Lin <jimmie.lin@gmail.com>

