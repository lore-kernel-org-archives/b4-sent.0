From: Ao Xu <ao.xu@amlogic.com>
Date: Fri, 18 Dec 2026 13:47:54 +0000
Subject: [PATCH 03/20] drm/meson: Add RDMA register buffer management
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-meson-vpu-pipeline-v1-3-f693ed1dc1d9@amlogic.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797601674; l=4900;
 i=ao.xu@amlogic.com; s=20261218; h=from:subject:message-id;
 bh=d7573jUN2a0L73IkSRT+As6WWT1gCCvVcfxoLYbhtdE=;
 b=zRoS2yDtZ+3o4KU+cO93zGHnFxI3zuFqTR+nB53nAF7eaePR1yg3ng1GJRA1/PdhNjHzgpkbV
 E/4Tz1Q3W+RAjIcI72dEs3FnS/tm9vV5BN4flTQgvsulC+QAskWy9Qy
X-Developer-Key: i=ao.xu@amlogic.com; a=ed25519;
 pk=duGfCOpxaKU6Z7ie8DKxuMHm87VSiFTXpNSxnh6xZbQ=
X-Endpoint-Received: by B4 Relay for ao.xu@amlogic.com/20261218 with auth_id=1920
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add double-buffered DMA memory management for RDMA channels.

Each channel maintains two DMA coherent buffers to prepare register
write commands while the other buffer is being consumed by the hardware.

Use an xarray to maintain a register-to-buffer-entry mapping, allowing
existing register values to be updated without appending duplicate
entries.

Provide APIs for appending, updating and reading cached register values,
as well as updating individual register bits.

Signed-off-by: Ao Xu <ao.xu@amlogic.com>
---
 drivers/gpu/drm/meson/meson_rdma.c | 110 +++++++++++++++++++++++++++++++++++++
 drivers/gpu/drm/meson/meson_rdma.h |   6 ++
 2 files changed, 116 insertions(+)

diff --git a/drivers/gpu/drm/meson/meson_rdma.c b/drivers/gpu/drm/meson/meson_rdma.c
index 853df0aea9f6..1227ea4dc7ef 100644
--- a/drivers/gpu/drm/meson/meson_rdma.c
+++ b/drivers/gpu/drm/meson/meson_rdma.c
@@ -73,6 +73,116 @@ struct meson_rdma_dev {
 	struct meson_rdma_channel *channels[MAX_RDMA_CHANNELS];
 	DECLARE_BITMAP(channel_bitmap, MAX_RDMA_CHANNELS);
 };
+
+static void meson_rdma_buf_reset(struct meson_rdma_buf *buf)
+{
+	buf->write_ptr = 0;
+	xa_destroy(&buf->reg_map);
+	xa_init(&buf->reg_map);
+}
+
+static struct meson_rdma_buf *meson_rdma_pending(struct meson_rdma_channel *chan)
+{
+	return &chan->buf[chan->pending];
+}
+
+int meson_rdma_start(struct meson_rdma_channel *ch)
+{
+	unsigned long flags;
+
+	spin_lock_irqsave(&ch->lock, flags);
+	if (ch->state != RDMA_IDLE) {
+		spin_unlock_irqrestore(&ch->lock, flags);
+		return -EBUSY;
+	}
+
+	meson_rdma_buf_reset(&ch->buf[ch->pending]);
+	ch->state = RDMA_PENDING;
+	spin_unlock_irqrestore(&ch->lock, flags);
+
+	return 0;
+}
+
+int meson_rdma_append_register(struct meson_rdma_channel *ch, u32 reg, u32 val)
+{
+	struct meson_rdma_buf *buf;
+	struct rdma_entry *entry;
+	unsigned long index;
+	void *xa_entry;
+
+	buf = meson_rdma_pending(ch);
+	if (buf->write_ptr >= buf->max_entries)
+		return -ENOMEM;
+	index = buf->write_ptr++;
+
+	entry = &buf->entry[index];
+	entry->reg = reg;
+	entry->val = val;
+
+	xa_entry = xa_store(&buf->reg_map, reg, xa_mk_value(index), GFP_ATOMIC);
+	if (xa_is_err(xa_entry)) {
+		memset(entry, 0, sizeof(*entry));
+		buf->write_ptr--;
+		return xa_err(xa_entry);
+	}
+
+	return 0;
+}
+
+int meson_rdma_write_register(struct meson_rdma_channel *ch, u32 reg, u32 val)
+{
+	struct meson_rdma_buf *buf;
+	struct rdma_entry *entry;
+	unsigned long index;
+	void *xa_entry;
+
+	buf = meson_rdma_pending(ch);
+	xa_entry = xa_load(&buf->reg_map, reg);
+	if (xa_entry) {
+		index = xa_to_value(xa_entry);
+		entry = &buf->entry[index];
+		entry->val = val;
+		return 0;
+	}
+
+	return meson_rdma_append_register(ch, reg, val);
+}
+
+u32 meson_rdma_cached_read(struct meson_rdma_channel *ch, u32 reg)
+{
+	struct meson_rdma_buf *buf;
+	struct rdma_entry *entry;
+	unsigned long index;
+	void *xa_entry;
+	struct meson_rdma_dev *rdma_dev;
+
+	buf = meson_rdma_pending(ch);
+	rdma_dev = ch->rdma_dev;
+
+	xa_entry = xa_load(&buf->reg_map, reg);
+	if (xa_entry) {
+		index = xa_to_value(xa_entry);
+		entry = &buf->entry[index];
+		return entry->val;
+	}
+
+	return readl(rdma_dev->base + _REG(reg));
+}
+
+int meson_rdma_write_register_bits(struct meson_rdma_channel *ch, u32 mask, u32 val, u32 reg)
+{
+	u32 old;
+	u32 new;
+
+	old = meson_rdma_cached_read(ch, reg);
+	new = (old & ~mask) | (val & mask);
+
+	if (new == old)
+		return 0;
+
+	return meson_rdma_write_register(ch, reg, new);
+}
+
 /*
  * Channel allocation only happens during driver
  * initialization and is not expected to be called
diff --git a/drivers/gpu/drm/meson/meson_rdma.h b/drivers/gpu/drm/meson/meson_rdma.h
index ffcf720ac718..29ae089bde5c 100644
--- a/drivers/gpu/drm/meson/meson_rdma.h
+++ b/drivers/gpu/drm/meson/meson_rdma.h
@@ -32,6 +32,7 @@ void meson_rdma_stop(struct meson_drm *priv);
 void meson_rdma_writel_sync(struct meson_drm *priv, uint32_t val, uint32_t reg);
 void meson_rdma_flush(struct meson_drm *priv);
 
+int meson_rdma_start(struct meson_rdma_channel *ch);
 void meson_rdma_channel_stop(struct meson_rdma_channel *ch);
 
 void meson_rdma_channel_set_callback(struct meson_rdma_channel *ch,
@@ -41,4 +42,9 @@ void meson_rdma_channel_unregister(struct meson_rdma_channel *ch);
 int meson_rdma_manager_init(struct meson_drm *priv);
 void meson_rdma_manager_remove(struct meson_drm *priv);
 
+int meson_rdma_append_register(struct meson_rdma_channel *ch, u32 reg, u32 val);
+int meson_rdma_write_register(struct meson_rdma_channel *ch, u32 reg, u32 val);
+u32 meson_rdma_cached_read(struct meson_rdma_channel *ch, u32 reg);
+int meson_rdma_write_register_bits(struct meson_rdma_channel *ch, u32 mask, u32 val, u32 reg);
+
 #endif /* __MESON_RDMA_H */

-- 
2.53.0

