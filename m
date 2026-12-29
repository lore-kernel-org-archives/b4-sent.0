From: Lewis Lakerink <lewis@retsim.com>
Date: Wed, 30 Dec 2026 10:14:37 +1100
Subject: [PATCH 1/2] mailbox: mtk-gpueb: clear rx_status before
 mbox_chan_received_data()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-upstream-mtk-gpueb-mbox-v1-1-e451d8ded5b2@retsim.com>
References: <20261230-upstream-mtk-gpueb-mbox-v1-0-e451d8ded5b2@retsim.com>
In-Reply-To: <20261230-upstream-mtk-gpueb-mbox-v1-0-e451d8ded5b2@retsim.com>
To: Jassi Brar <jassisinghbrar@gmail.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
Cc: Nicolas Frattaroli <nicolas.frattaroli@collabora.com>, 
 Venkat Yadlapati <venkat.yadlapati@gmail.com>, 
 linux-mediatek@lists.infradead.org, linux-arm-kernel@lists.infradead.org, 
 linux-kernel@vger.kernel.org, Lewis Lakerink <lewis@retsim.com>, 
 stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798586112; l=3249;
 i=lewis@retsim.com; s=default; h=from:subject:message-id;
 bh=Adeg5uVzTMdY6IKgTwvlHOeFM1HcZ9heQ5tEKvEg4YE=;
 b=gfkQyFkyRMUzUluWRWvOJE5l3yLgIvkT91LIERreD8MWq47xtucuizJnMJjEWTx8E/gF4A7a4
 ExI4VBK9vigDITHb3MyfMGE+DFRD+goSmsmAPsVMXjikybDq0V9XI4f
X-Developer-Key: i=lewis@retsim.com; a=ed25519;
 pk=CexlkDNYh7/WrDMRbcGAlwteGmxj/CqQNuMsW1iGNOs=
X-Endpoint-Received: by B4 Relay for lewis@retsim.com/default with auth_id=2048
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mtk_gpueb_mbox_thread() calls mbox_chan_received_data() before clearing
ch->rx_status, so the client's rx_callback runs while ch->rx_status is
still GPUEB_MBOX_FULL.

In mtk-mfg-pmdomain, mtk_mfg_mbox_rx_callback() completes rx_done and
wakes mtk_mfg_send_ipi() on another CPU. During mtk_mfg_power_on(),
mtk_mfg_power_control() is immediately followed by mtk_mfg_set_oppidx()
on the same gpufreq channel. If that second send reaches
mtk_gpueb_mbox_send_data() before the IRQ thread clears ch->rx_status,
atomic_read(&ch->rx_status) is still non-zero and send_data() returns
-EBUSY.

Because mtk-mfg-pmdomain has tx_block set to false on the gpufreq
channel and this controller uses txdone_poll, msg_submit() in
drivers/mailbox/mailbox.c leaves the stack-allocated message pointer
from mtk_mfg_set_oppidx() in chan->msg_data[] with chan->active_req
still MBOX_NO_MSG, and doesn't start poll_hrt. mbox_send_message() still
returns a non-negative ring-buffer index, so mtk_mfg_send_ipi() waits
500 ms and fails with -ETIMEDOUT, returning while chan->msg_data[] still
points at the popped stack frame.

Clear ch->rx_status from GPUEB_MBOX_FULL to 0 with atomic_cmpxchg()
before calling mbox_chan_received_data(). Using atomic_cmpxchg() avoids
overwriting GPUEB_MBOX_BLOCKED if mtk_gpueb_mbox_shutdown() runs
concurrently, and orders the clear before the callback even for clients
that don't use a lock or completion. Because buf is already copied out
of MMIO, GPUEB_MBOX_CTL_IRQ_CLR is already written, and IRQF_ONESHOT
keeps the IRQ masked until mtk_gpueb_mbox_thread() returns, clearing
rx_status here doesn't allow concurrent RX re-entry.

On a Lenovo Chromebook Plus 14 (google,navi-sku5, MT8196) running v7.4
with the cabochon/linux rauru-7.3 patches and local mtk-mfg-pmdomain
GHPM/clock fixes, mtk_mfg_power_on() hit "Failed to set OPP 51:
-ETIMEDOUT" 7 times across 4 of 5 boots before this change (I didn't log
-EBUSY directly). Moving the clear before mbox_chan_received_data()
stopped the timeouts across 6 subsequent boots, excluding an
intermediate failed clock-gating test boot. Five of those boots ran an
earlier atomic_set() version (including 11,556 genpd power cycles on one
boot), and a follow-up boot ran this exact atomic_cmpxchg() patch across
600 genpd power cycles and 5/5 s2idle cycles, all with zero mailbox
errors.

Fixes: dbca0eabb821 ("mailbox: add MediaTek GPUEB IPI mailbox")
Cc: stable@vger.kernel.org
Signed-off-by: Lewis Lakerink <lewis@retsim.com>
---
 drivers/mailbox/mtk-gpueb-mailbox.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/mailbox/mtk-gpueb-mailbox.c b/drivers/mailbox/mtk-gpueb-mailbox.c
index cb5d830f76..6640ae33bc 100644
--- a/drivers/mailbox/mtk-gpueb-mailbox.c
+++ b/drivers/mailbox/mtk-gpueb-mailbox.c
@@ -116,8 +116,8 @@ static irqreturn_t mtk_gpueb_mbox_thread(int irq, void *data)
 
 		mtk_gpueb_mbox_read_rx(buf, ch);
 		writel(BIT(ch->num), ch->ebm->mbox_ctl + GPUEB_MBOX_CTL_IRQ_CLR);
+		atomic_cmpxchg(&ch->rx_status, GPUEB_MBOX_FULL, 0);
 		mbox_chan_received_data(&ch->ebm->mbox.chans[ch->num], buf);
-		atomic_set(&ch->rx_status, 0);
 		return IRQ_HANDLED;
 	}
 

-- 
2.53.0.697.g625c4fb2daa

