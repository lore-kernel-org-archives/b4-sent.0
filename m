From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:04:41 +0530
Subject: [PATCH 4/6] mailbox: mtk-gpueb: Add MT6983
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-gpu-v1-4-dce6149d3a96@yahoo.com>
References: <20261213-aries-gpu-v1-0-dce6149d3a96@yahoo.com>
In-Reply-To: <20261213-aries-gpu-v1-0-dce6149d3a96@yahoo.com>
To: Daniel Almeida <daniel.almeida@collabora.com>, 
 Alice Ryhl <aliceryhl@google.com>, 
 Boris Brezillon <boris.brezillon@collabora.com>, 
 Steven Price <steven.price@arm.com>, Liviu Dudau <liviu.dudau@arm.com>, 
 Akash Goel <akash.goel@arm.com>, Karunika Choo <karunika.choo@arm.com>, 
 Lukas Zapolskas <lukas.zapolskas@arm.com>, 
 Chris Diamand <chris.diamand@arm.com>, David Airlie <airlied@gmail.com>, 
 Simona Vetter <simona@ffwll.ch>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Jassi Brar <jassisinghbrar@gmail.com>, 
 Nicolas Frattaroli <nicolas.frattaroli@collabora.com>, 
 Ulf Hansson <ulfh@kernel.org>
Cc: dri-devel@lists.freedesktop.org, rust-for-linux@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 linux-pm@vger.kernel.org, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150878; l=3168;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=iDmisQeiXWLifq/jrq6m39QoUlzNlyvPAJjbTthlDho=;
 b=MJcxmqJXduKTk0nYkMEr5MSZDTtSBBHLuVOdUjln3q23WVG3Il1ZT8jH9UmaHVqtuUHXjNmc+
 L8O/K1UXtVbB/eI3muzRzWA3aynB8gIxL16/SrCOYKDl0UM7unuI7qD
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the GPUEB mailbox of the MT6983 (Dimensity 9000), with the channel
layout of its firmware. Its clock isn't controlled by the kernel, so make
the clock optional.

The GPU power domain waits for GPUEB replies in the noirq suspend and
resume phases: keep the interrupt enabled during suspend on MT6983.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 drivers/mailbox/mtk-gpueb-mailbox.c | 26 ++++++++++++++++++++++++--
 1 file changed, 24 insertions(+), 2 deletions(-)

diff --git a/drivers/mailbox/mtk-gpueb-mailbox.c b/drivers/mailbox/mtk-gpueb-mailbox.c
index cb5d830f760a..34d229ef5746 100644
--- a/drivers/mailbox/mtk-gpueb-mailbox.c
+++ b/drivers/mailbox/mtk-gpueb-mailbox.c
@@ -75,6 +75,7 @@ struct mtk_gpueb_mbox_chan_desc {
 };
 
 struct mtk_gpueb_mbox_variant {
+	bool irq_no_suspend;
 	const u8 num_channels;
 	const struct mtk_gpueb_mbox_chan_desc channels[] __counted_by(num_channels);
 };
@@ -150,6 +151,7 @@ static int mtk_gpueb_mbox_send_data(struct mbox_chan *chan, void *data)
 static int mtk_gpueb_mbox_startup(struct mbox_chan *chan)
 {
 	struct mtk_gpueb_mbox_chan *ch = chan->con_priv;
+	unsigned long irq_flags = IRQF_SHARED | IRQF_ONESHOT;
 	int ret;
 
 	atomic_set(&ch->rx_status, 0);
@@ -163,8 +165,12 @@ static int mtk_gpueb_mbox_startup(struct mbox_chan *chan)
 
 	writel(BIT(ch->num), ch->ebm->mbox_ctl + GPUEB_MBOX_CTL_IRQ_CLR);
 
+	/* The GPU power domain waits for GPUEB replies in the noirq phases. */
+	if (ch->ebm->v->irq_no_suspend)
+		irq_flags |= IRQF_NO_SUSPEND;
+
 	ret = devm_request_threaded_irq(ch->ebm->dev, ch->ebm->irq, mtk_gpueb_mbox_isr,
-					mtk_gpueb_mbox_thread, IRQF_SHARED | IRQF_ONESHOT,
+					mtk_gpueb_mbox_thread, irq_flags,
 					ch->full_name, ch);
 	if (ret) {
 		dev_err(ch->ebm->dev, "Failed to request IRQ: %pe\n",
@@ -224,7 +230,7 @@ static int mtk_gpueb_mbox_probe(struct platform_device *pdev)
 	if (ebm->irq < 0)
 		return ebm->irq;
 
-	ebm->clk = devm_clk_get_prepared(ebm->dev, NULL);
+	ebm->clk = devm_clk_get_optional_prepared(ebm->dev, NULL);
 	if (IS_ERR(ebm->clk))
 		return dev_err_probe(ebm->dev, PTR_ERR(ebm->clk),
 				     "Failed to get 'eb' clock\n");
@@ -298,7 +304,23 @@ static const struct mtk_gpueb_mbox_variant mtk_gpueb_mbox_mt8196 = {
 	},
 };
 
+static const struct mtk_gpueb_mbox_variant mtk_gpueb_mbox_mt6983 = {
+	.irq_no_suspend = true,
+	.num_channels = 8,
+	.channels = {
+		{ "fast-dvfs-event", 0, 0x0000, 16, 0x00ac, 16 },
+		{ "gpufreq",         1, 0x0010, 32, 0x00bc, 32 },
+		{ "sleep",           2, 0x0030, 12, 0x00dc,  4 },
+		{ "timer",           3, 0x003c, 12, 0x00e0,  4 },
+		{ "fhctl",           4, 0x0048, 36, 0x00e4,  4 },
+		{ "ccf",             5, 0x006c, 16, 0x00e8, 16 },
+		{ "gpumpu",          6, 0x007c, 24, 0x00f8,  4 },
+		{ "fast-dvfs",       7, 0x0094, 24, 0x00fc, 24 },
+	},
+};
+
 static const struct of_device_id mtk_gpueb_mbox_of_ids[] = {
+	{ .compatible = "mediatek,mt6983-gpueb-mbox", .data = &mtk_gpueb_mbox_mt6983 },
 	{ .compatible = "mediatek,mt8196-gpueb-mbox", .data = &mtk_gpueb_mbox_mt8196 },
 	{ /* Sentinel */ }
 };

-- 
2.56.1

