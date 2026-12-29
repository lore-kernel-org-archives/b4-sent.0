From: Lewis Lakerink <lewis@retsim.com>
Date: Wed, 30 Dec 2026 10:14:38 +1100
Subject: [PATCH 2/2] mailbox: mtk-gpueb: request IRQ with IRQF_NO_SUSPEND
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-upstream-mtk-gpueb-mbox-v1-2-e451d8ded5b2@retsim.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798586112; l=3116;
 i=lewis@retsim.com; s=default; h=from:subject:message-id;
 bh=5kh5Qd1/OkHRwm1DDKLHi0a4Z07cU5rnkGOeiGnaPD8=;
 b=3L+bwhzLS7AIfOAYcyHocuI/sWwTJl/nbizARcgA25GNHdVW25KJos74MhOJk7w9xOp1g0/05
 apePnhKzTBiC/pBrj7aKKFXomSvIzemBJdmd81fdSSt4zjXChwlDFiI
X-Developer-Key: i=lewis@retsim.com; a=ed25519;
 pk=CexlkDNYh7/WrDMRbcGAlwteGmxj/CqQNuMsW1iGNOs=
X-Endpoint-Received: by B4 Relay for lewis@retsim.com/default with auth_id=2048
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mtk-mfg-pmdomain registers a generic_pm_domain whose power_off() and
power_on() callbacks send synchronous GPUEB IPIs and wait up to 500 ms
for an RX IRQ reply.

During system suspend, genpd_prepare() increments genpd->prepared_count,
which prevents runtime genpd_power_off() from powering down an active
domain and defers power_off() to genpd_suspend_noirq(), after
suspend_device_irqs() has disabled regular device IRQs. On resume,
genpd_resume_noirq() calls power_on() before resume_device_irqs().

Because mtk_gpueb_mbox_startup() requests the mailbox IRQ without
IRQF_NO_SUSPEND, the IRQ is masked during noirq suspend and resume.
mtk_mfg_power_control(mfg, false) then times out inside noirq suspend
and leaves the GPUEB mailbox wedged across resume:

  PM: late suspend of devices complete after 4.821 msecs
  mtk-mfg-pmdomain 4b09fd00.performance-controller: power_control failed: -ETIMEDOUT
  PM: noirq suspend of devices complete after 602.521 msecs
  ...
  PM: suspend exit
  mtk-mfg-pmdomain 4b09fd00.performance-controller: Cannot send sleep command: -ETIME
  mtk-mfg-pmdomain 4b09fd00.performance-controller: eb_off failed: -ETIME
  mtk-mfg-pmdomain 4b09fd00.performance-controller: Failed to set OPP 51: -ETIMEDOUT
  panthor 48000000.gpu: [drm] *ERROR* Soft reset timeout
  ...
  mtk-gpueb-mbox 4b09fd80.mailbox: Try increasing MBOX_TX_QUEUE_LEN
  mtk-mfg-pmdomain 4b09fd00.performance-controller: Cannot send GPUFreq IPI command: -ENOBUFS

Request the IRQ with IRQF_NO_SUSPEND so GPUEB mailbox replies keep
working through noirq suspend and resume. Although IRQF_SHARED is set,
the hardware IRQ (GIC_SPI 608 on MT8196) is dedicated to this mailbox
controller and only shared internally across channels opened in
mtk_gpueb_mbox_startup(), so every action on the line passes
IRQF_NO_SUSPEND (matching drivers/mailbox/mailbox-th1520.c and
drivers/mailbox/imx-mailbox.c).

Tested on a Lenovo Chromebook Plus 14 (google,navi-sku5, MT8196)
running v7.4 with the cabochon/linux rauru-7.3 patches and local
mtk-mfg-pmdomain GHPM/clock fixes: 16/16 s2idle cycles passed with no
mailbox or panthor errors.

Fixes: dbca0eabb821 ("mailbox: add MediaTek GPUEB IPI mailbox")
Cc: stable@vger.kernel.org
Signed-off-by: Lewis Lakerink <lewis@retsim.com>
---
 drivers/mailbox/mtk-gpueb-mailbox.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/drivers/mailbox/mtk-gpueb-mailbox.c b/drivers/mailbox/mtk-gpueb-mailbox.c
index 6640ae33bc..c445bcbac7 100644
--- a/drivers/mailbox/mtk-gpueb-mailbox.c
+++ b/drivers/mailbox/mtk-gpueb-mailbox.c
@@ -164,7 +164,8 @@ static int mtk_gpueb_mbox_startup(struct mbox_chan *chan)
 	writel(BIT(ch->num), ch->ebm->mbox_ctl + GPUEB_MBOX_CTL_IRQ_CLR);
 
 	ret = devm_request_threaded_irq(ch->ebm->dev, ch->ebm->irq, mtk_gpueb_mbox_isr,
-					mtk_gpueb_mbox_thread, IRQF_SHARED | IRQF_ONESHOT,
+					mtk_gpueb_mbox_thread,
+					IRQF_SHARED | IRQF_ONESHOT | IRQF_NO_SUSPEND,
 					ch->full_name, ch);
 	if (ret) {
 		dev_err(ch->ebm->dev, "Failed to request IRQ: %pe\n",

-- 
2.53.0.697.g625c4fb2daa

