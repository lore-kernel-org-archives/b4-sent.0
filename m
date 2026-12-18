From: Ao Xu <ao.xu@amlogic.com>
Date: Fri, 18 Dec 2026 13:47:55 +0000
Subject: [PATCH 04/20] drm/meson: Add RDMA channel hardware configuration
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-meson-vpu-pipeline-v1-4-f693ed1dc1d9@amlogic.com>
References: <20261218-meson-vpu-pipeline-v1-0-f693ed1dc1d9@amlogic.com>
In-Reply-To: <20261218-meson-vpu-pipeline-v1-0-f693ed1dc1d9@amlogic.com>
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Kevin Hilman <khilman@baylibre.com>, 
 Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>
Cc: dri-devel@lists.freedesktop.org, linux-amlogic@lists.infradead.org, 
 devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-kernel@vger.kernel.org, Ao Xu <ao.xu@amlogic.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797601674; l=8129;
 i=ao.xu@amlogic.com; s=20261218; h=from:subject:message-id;
 bh=oLD8LSScrPBL86rYetlxJ/KnTo7Ii10iy/FYEkJ3DYc=;
 b=JfZXyf3F7q+6t14x0lvVqGpdpxE0ZGMZSH+EAdGFqCI3R24KZ9HTxje2AHj6Siauv1F6T6i8w
 +ybJaApnJFuDSwNUCEDzmQ/KJk/U8ZB2yn7eXfE0fgSvOANvLTo47DC
X-Developer-Key: i=ao.xu@amlogic.com; a=ed25519;
 pk=duGfCOpxaKU6Z7ie8DKxuMHm87VSiFTXpNSxnh6xZbQ=
X-Endpoint-Received: by B4 Relay for ao.xu@amlogic.com/20261218 with auth_id=1920
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add hardware configuration support for individual RDMA channels.

Describe the hardware register layout using channel group configurations
to handle different trigger, read/write and address type register layouts.

Configure the trigger source, transfer direction and address type for
each channel. Program the DMA buffer address registers and provide APIs
to configure and stop RDMA channel execution.

Signed-off-by: Ao Xu <ao.xu@amlogic.com>
---
 drivers/gpu/drm/meson/meson_rdma.c | 239 +++++++++++++++++++++++++++++++++++++
 drivers/gpu/drm/meson/meson_rdma.h |   3 +
 2 files changed, 242 insertions(+)

diff --git a/drivers/gpu/drm/meson/meson_rdma.c b/drivers/gpu/drm/meson/meson_rdma.c
index 1227ea4dc7ef..915971659333 100644
--- a/drivers/gpu/drm/meson/meson_rdma.c
+++ b/drivers/gpu/drm/meson/meson_rdma.c
@@ -72,8 +72,72 @@ struct meson_rdma_dev {
 
 	struct meson_rdma_channel *channels[MAX_RDMA_CHANNELS];
 	DECLARE_BITMAP(channel_bitmap, MAX_RDMA_CHANNELS);
+
+	const struct meson_rdma_channel_group *groups;
+	u32 num_groups;
 };
 
+struct meson_rdma_channel_group {
+	u32 reg;
+
+	u8 first_chan;
+	u8 num_chan;
+	u8 trig_shift;
+	u8 trig_width;
+	u8 trig_stride;
+
+	u8 rw_shift;
+	u8 rw_stride;
+
+	u8 addr_shift;
+	u8 addr_stride;
+};
+
+static const struct meson_rdma_channel_group rdma_groups[] = {
+	/* channel 1-3 */
+	{
+		.reg = RDMA_ACCESS_AUTO,
+		.first_chan = 1,
+		.num_chan = 3,
+
+		.trig_shift = 8,
+		.trig_width = 8,
+		.trig_stride = 8,
+
+		.rw_shift = 5,
+		.rw_stride = 1,
+
+		.addr_shift = 1,
+		.addr_stride = 1,
+	},
+
+	/* channel 4-7 */
+	{
+		.reg = RDMA_ACCESS_AUTO2,
+		.first_chan = 4,
+		.num_chan = 4,
+
+		.rw_shift = 4,
+		.rw_stride = 1,
+
+		.addr_shift = 0,
+		.addr_stride = 1,
+	},
+
+	/* channel 4-7 */
+	{
+		.reg = RDMA_ACCESS_AUTO3,
+		.first_chan = 4,
+		.num_chan = 4,
+
+		.trig_shift = 0,
+		.trig_width = 8,
+		.trig_stride = 8,
+	},
+};
+
+static void meson_rdma_channel_stop_locked(struct meson_rdma_channel *ch);
+
 static void meson_rdma_buf_reset(struct meson_rdma_buf *buf)
 {
 	buf->write_ptr = 0;
@@ -347,6 +411,9 @@ int meson_rdma_manager_init(struct meson_drm *priv)
 		return ret;
 	rdma_dev->irq = ret;
 
+	rdma_dev->groups = rdma_groups;
+	rdma_dev->num_groups = ARRAY_SIZE(rdma_groups);
+
 	writel_relaxed(RDMA_CTRL_SW_RESET,
 		       priv->io_base + _REG(RDMA_CTRL));
 	writel_relaxed(RDMA_DEFAULT_CONFIG |
@@ -379,8 +446,180 @@ void meson_rdma_manager_remove(struct meson_drm *priv)
 	priv->rdma_dev = NULL;
 }
 
+static const struct meson_rdma_channel_group *
+meson_rdma_find_group(struct meson_rdma_dev *rdma, struct meson_rdma_channel *ch,
+		bool need_trig, bool need_rw, bool need_addr)
+{
+	int i;
+
+	for (i = 0; i < rdma->num_groups; i++) {
+		const struct meson_rdma_channel_group *g = &rdma->groups[i];
+
+		if (ch->id < g->first_chan ||
+		    ch->id >= g->first_chan + g->num_chan)
+			continue;
+
+		if (need_trig && !g->trig_width)
+			continue;
+
+		if (need_rw && !g->rw_stride)
+			continue;
+
+		if (need_addr && !g->addr_stride)
+			continue;
+
+		return g;
+	}
+
+	return NULL;
+}
+
+static void meson_rdma_set_trigger(struct meson_rdma_dev *rdma,
+			     struct meson_rdma_channel *ch, u32 trig)
+{
+	const struct meson_rdma_channel_group *g;
+	u32 idx, shift, mask, val;
+
+	g = meson_rdma_find_group(rdma, ch, true, false, false);
+	if (!g)
+		return;
+
+	idx = ch->id - g->first_chan;
+
+	shift = g->trig_shift + idx * g->trig_stride;
+	mask = GENMASK(shift + g->trig_width - 1, shift);
+
+	val = readl(rdma->base + _REG(g->reg));
+	val &= ~mask;
+	val |= (trig << shift) & mask;
+
+	writel(val, rdma->base + _REG(g->reg));
+}
+
+static void meson_rdma_set_rw(struct meson_rdma_dev *rdma,
+			struct meson_rdma_channel *ch, bool write)
+{
+	const struct meson_rdma_channel_group *g;
+	u32 idx, shift, mask, val;
+
+	g = meson_rdma_find_group(rdma, ch, false, true, false);
+	if (!g)
+		return;
+
+	idx = ch->id - g->first_chan;
+
+	shift = g->rw_shift + idx * g->rw_stride;
+	mask = BIT(shift);
+
+	val = readl(rdma->base + _REG(g->reg));
+	val &= ~mask;
+
+	if (write)
+		val |= mask;
+
+	writel_relaxed(val, rdma->base + _REG(g->reg));
+}
+
+static void meson_rdma_set_addr_type(struct meson_rdma_dev *rdma,
+			       struct meson_rdma_channel *ch, bool type)
+{
+	const struct meson_rdma_channel_group *g;
+	u32 idx, shift, mask, val;
+
+	g = meson_rdma_find_group(rdma, ch, false, false, true);
+	if (!g)
+		return;
+
+	idx = ch->id - g->first_chan;
+
+	shift = g->addr_shift + idx * g->addr_stride;
+	mask = BIT(shift);
+
+	val = readl(rdma->base + _REG(g->reg));
+	val &= ~mask;
+	val |= (type ? mask : 0);
+
+	writel_relaxed(val, rdma->base + _REG(g->reg));
+}
+
+static void meson_rdma_set_addr_reg(struct meson_rdma_dev *rdma,
+			       struct meson_rdma_channel *ch, struct meson_rdma_buf *buf)
+{
+	dma_addr_t start_addr, end_addr;
+
+	start_addr = buf->dma_addr;
+	end_addr = buf->dma_addr + buf->write_ptr * RDMA_DESC_SIZE - 1;
+
+	WARN_ON_ONCE(upper_32_bits(start_addr));
+	WARN_ON_ONCE(upper_32_bits(end_addr));
+
+	writel_relaxed(lower_32_bits(start_addr), rdma->base +
+		       _REG(RDMA_AHB_START_ADDR_MAN + ch->id * 2));
+	writel_relaxed(lower_32_bits(end_addr), rdma->base +
+		       _REG(RDMA_AHB_END_ADDR_MAN + ch->id * 2));
+}
+
+int meson_rdma_channel_config(struct meson_rdma_channel *ch,
+			      enum meson_rdma_trigger_type trig,
+			      bool write, bool addr_type)
+{
+	struct meson_rdma_dev *rdma_dev = ch->rdma_dev;
+	struct meson_rdma_buf *buf;
+	unsigned long flags, reg_flags;
+	int ret = 0;
+
+	spin_lock_irqsave(&ch->lock, flags);
+	if (ch->state != RDMA_PENDING) {
+		ret = -EBUSY;
+		goto unlock;
+	}
+
+	buf = &ch->buf[ch->pending];
+	if (!buf->write_ptr) {
+		ret = -EINVAL;
+		goto unlock;
+	}
+
+	/* Make coherent DMA descriptor stores visible before arming RDMA. */
+	dma_wmb();
+
+	spin_lock_irqsave(&rdma_dev->reg_lock, reg_flags);
+	meson_rdma_set_trigger(rdma_dev, ch, RDMA_ACCESS_TRIGGER_STOP);
+	meson_rdma_set_rw(rdma_dev, ch, write);
+	meson_rdma_set_addr_type(rdma_dev, ch, addr_type);
+	meson_rdma_set_addr_reg(rdma_dev, ch, buf);
+
+	/* Publish buffer ownership and state before hardware can complete. */
+	swap(ch->active, ch->pending);
+	ch->state = RDMA_RUNNING;
+	meson_rdma_set_trigger(rdma_dev, ch, trig);
+	spin_unlock_irqrestore(&rdma_dev->reg_lock, reg_flags);
+
+unlock:
+	spin_unlock_irqrestore(&ch->lock, flags);
+	return ret;
+}
+
+static void meson_rdma_channel_stop_locked(struct meson_rdma_channel *ch)
+{
+	struct meson_rdma_dev *rdma_dev = ch->rdma_dev;
+	unsigned long flags;
+
+	spin_lock_irqsave(&rdma_dev->reg_lock, flags);
+	meson_rdma_set_trigger(rdma_dev, ch, RDMA_ACCESS_TRIGGER_STOP);
+	writel_bits_relaxed(BIT(24 + ch->id), BIT(24 + ch->id),
+			    rdma_dev->base + _REG(RDMA_CTRL));
+	spin_unlock_irqrestore(&rdma_dev->reg_lock, flags);
+}
+
 void meson_rdma_channel_stop(struct meson_rdma_channel *ch)
 {
+	unsigned long flags;
+
+	spin_lock_irqsave(&ch->lock, flags);
+	meson_rdma_channel_stop_locked(ch);
+	ch->state = RDMA_IDLE;
+	spin_unlock_irqrestore(&ch->lock, flags);
 }
 
 int meson_rdma_init(struct meson_drm *priv)
diff --git a/drivers/gpu/drm/meson/meson_rdma.h b/drivers/gpu/drm/meson/meson_rdma.h
index 29ae089bde5c..6e181baf6d91 100644
--- a/drivers/gpu/drm/meson/meson_rdma.h
+++ b/drivers/gpu/drm/meson/meson_rdma.h
@@ -33,6 +33,9 @@ void meson_rdma_writel_sync(struct meson_drm *priv, uint32_t val, uint32_t reg);
 void meson_rdma_flush(struct meson_drm *priv);
 
 int meson_rdma_start(struct meson_rdma_channel *ch);
+int meson_rdma_channel_config(struct meson_rdma_channel *ch,
+			      enum meson_rdma_trigger_type trig,
+			      bool write, bool addr_type);
 void meson_rdma_channel_stop(struct meson_rdma_channel *ch);
 
 void meson_rdma_channel_set_callback(struct meson_rdma_channel *ch,

-- 
2.53.0

