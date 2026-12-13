From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:04:42 +0530
Subject: [PATCH 5/6] pmdomain: mediatek: mtk-mfg: Move the firmware ABI to
 the variant
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-gpu-v1-5-dce6149d3a96@yahoo.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150878; l=6373;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=V03GPXKV98FeMt5/6pnTU7iJGMZvZ6TKsSmCZ+LvwUw=;
 b=2B72ytGLcJlieIUVIZGHPwvfwcgj/ZwB1Jdc5XUg2DlzLXDhjhTGJL/2Hgg6Ggue2D0r6TXtk
 Z7o6xYc8b3nAfVAzZKoU7M/kawwhZjLexALk48akWxsmETvpQp1hRle
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Older GPUEB firmware, as on the MT6983, has a different IPI message
format and command set, and a different shared memory layout.

Move the IPI commands and the shared memory offsets to the variant data,
and factor out sending an IPI and waiting for its reply. Also clear a
reply that arrived after its request timed out before sending the next
request, so that it isn't taken for the reply to that one.

No functional change otherwise.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 drivers/pmdomain/mediatek/mtk-mfg-pmdomain.c | 72 +++++++++++++++++++++-------
 1 file changed, 56 insertions(+), 16 deletions(-)

diff --git a/drivers/pmdomain/mediatek/mtk-mfg-pmdomain.c b/drivers/pmdomain/mediatek/mtk-mfg-pmdomain.c
index a52e71b3912a..8607da69caf4 100644
--- a/drivers/pmdomain/mediatek/mtk-mfg-pmdomain.c
+++ b/drivers/pmdomain/mediatek/mtk-mfg-pmdomain.c
@@ -284,7 +284,19 @@ struct mtk_mfg_variant {
 	unsigned int num_regulators;
 	/** @turbo_below: opp indices below this value are considered turbo */
 	unsigned int turbo_below;
+	/** @ipi_timeout_ms: how long to wait for a GPUEB reply */
+	unsigned int ipi_timeout_ms;
+	/** @reg_freq_gpu: shared memory offset of current GPU freq in kHz */
+	u16 reg_freq_gpu;
+	/** @reg_freq_stack: shared memory offset of current stack freq in kHz */
+	u16 reg_freq_stack;
+	/** @reg_shader_present: shared memory offset of the shader core mask */
+	u16 reg_shader_present;
 	int (*init)(struct mtk_mfg *mfg);
+	int (*init_shared_mem)(struct mtk_mfg *mfg);
+	int (*read_opp_tables)(struct mtk_mfg *mfg);
+	int (*power_control)(struct mtk_mfg *mfg, bool enabled);
+	int (*set_oppidx)(struct mtk_mfg *mfg, unsigned int opp_idx);
 };
 
 static inline struct mtk_mfg *mtk_mfg_from_genpd(struct generic_pm_domain *pd)
@@ -307,7 +319,7 @@ static unsigned long mtk_mfg_recalc_rate_gpu(struct clk_hw *hw,
 {
 	struct mtk_mfg *mfg = container_of(hw, struct mtk_mfg, clk_core_hw);
 
-	return readl(mfg->shared_mem + GF_REG_FREQ_OUT_GPU) * HZ_PER_KHZ;
+	return readl(mfg->shared_mem + mfg->variant->reg_freq_gpu) * HZ_PER_KHZ;
 }
 
 static unsigned long mtk_mfg_recalc_rate_stack(struct clk_hw *hw,
@@ -315,7 +327,7 @@ static unsigned long mtk_mfg_recalc_rate_stack(struct clk_hw *hw,
 {
 	struct mtk_mfg *mfg = container_of(hw, struct mtk_mfg, clk_stack_hw);
 
-	return readl(mfg->shared_mem + GF_REG_FREQ_OUT_STK) * HZ_PER_KHZ;
+	return readl(mfg->shared_mem + mfg->variant->reg_freq_stack) * HZ_PER_KHZ;
 }
 
 static const struct clk_ops mtk_mfg_clk_gpu_ops = {
@@ -420,6 +432,33 @@ static int mtk_mfg_eb_off(struct mtk_mfg *mfg)
 	return 0;
 }
 
+/* Send @msg on the gpufreq channel and wait for the reply to land in rx_data */
+static int mtk_mfg_ipi_xfer(struct mtk_mfg *mfg, void *msg)
+{
+	struct device *dev = &mfg->pdev->dev;
+	unsigned long wait;
+	int ret;
+
+	/*
+	 * A reply that arrived after a previous request timed out has already
+	 * completed rx_done: don't take it for the reply to this one.
+	 */
+	reinit_completion(&mfg->gf_mbox->rx_done);
+
+	ret = mbox_send_message(mfg->gf_mbox->ch, msg);
+	if (ret < 0) {
+		dev_err(dev, "Cannot send GPUFreq IPI command: %pe\n", ERR_PTR(ret));
+		return ret;
+	}
+
+	wait = wait_for_completion_timeout(&mfg->gf_mbox->rx_done,
+					   msecs_to_jiffies(mfg->variant->ipi_timeout_ms));
+	if (!wait)
+		return -ETIMEDOUT;
+
+	return 0;
+}
+
 /**
  * mtk_mfg_send_ipi - synchronously send an IPI message on the gpufreq channel
  * @mfg: pointer to this driver instance's private &struct mtk_mfg
@@ -434,20 +473,13 @@ static int mtk_mfg_eb_off(struct mtk_mfg *mfg)
 static int mtk_mfg_send_ipi(struct mtk_mfg *mfg, struct mtk_mfg_ipi_msg *msg)
 {
 	struct device *dev = &mfg->pdev->dev;
-	unsigned long wait;
 	int ret;
 
 	msg->magic = mfg->ipi_magic;
 
-	ret = mbox_send_message(mfg->gf_mbox->ch, msg);
-	if (ret < 0) {
-		dev_err(dev, "Cannot send GPUFreq IPI command: %pe\n", ERR_PTR(ret));
+	ret = mtk_mfg_ipi_xfer(mfg, msg);
+	if (ret)
 		return ret;
-	}
-
-	wait = wait_for_completion_timeout(&mfg->gf_mbox->rx_done, msecs_to_jiffies(500));
-	if (!wait)
-		return -ETIMEDOUT;
 
 	msg = mfg->gf_mbox->rx_data;
 
@@ -624,7 +656,15 @@ static const struct mtk_mfg_variant mtk_mfg_mt8196_variant = {
 	.regulator_names = mtk_mfg_mt8196_regulators,
 	.num_regulators = ARRAY_SIZE(mtk_mfg_mt8196_regulators),
 	.turbo_below = 7,
+	.ipi_timeout_ms = 500,
+	.reg_freq_gpu = GF_REG_FREQ_OUT_GPU,
+	.reg_freq_stack = GF_REG_FREQ_OUT_STK,
+	.reg_shader_present = GF_REG_SHADER_PRESENT,
 	.init = mtk_mfg_mt8196_init,
+	.init_shared_mem = mtk_mfg_init_shared_mem,
+	.read_opp_tables = mtk_mfg_read_opp_tables,
+	.power_control = mtk_mfg_power_control,
+	.set_oppidx = mtk_mfg_set_oppidx,
 };
 
 static void mtk_mfg_mbox_rx_callback(struct mbox_client *cl, void *mssg)
@@ -724,7 +764,7 @@ static int mtk_mfg_power_on(struct generic_pm_domain *pd)
 
 	mfg->ipi_magic = readl(mfg->gpr + GPR_IPI_MAGIC);
 
-	ret = mtk_mfg_power_control(mfg, true);
+	ret = mfg->variant->power_control(mfg, true);
 	if (ret)
 		goto err_eb_off;
 
@@ -756,7 +796,7 @@ static int mtk_mfg_power_off(struct generic_pm_domain *pd)
 	struct device *dev = &mfg->pdev->dev;
 	int ret;
 
-	ret = mtk_mfg_power_control(mfg, false);
+	ret = mfg->variant->power_control(mfg, false);
 	if (ret) {
 		dev_err(dev, "power_control failed: %pe\n", ERR_PTR(ret));
 		return ret;
@@ -896,7 +936,7 @@ static int mtk_mfg_init_nvmem_provider(struct mtk_mfg *mfg)
 		return dev_err_probe(dev, PTR_ERR(nvdev), "Couldn't register nvmem provider\n");
 
 	cell.name = "shader-present";
-	cell.offset = GF_REG_SHADER_PRESENT;
+	cell.offset = mfg->variant->reg_shader_present;
 	cell.bytes = 4;
 	cell.np = of_get_child_by_name(dev->of_node, cell.name);
 
@@ -1006,13 +1046,13 @@ static int mtk_mfg_probe(struct platform_device *pdev)
 		goto err_free_mbox;
 	}
 
-	ret = mtk_mfg_init_shared_mem(mfg);
+	ret = data->init_shared_mem(mfg);
 	if (ret) {
 		dev_err_probe(dev, ret, "Couldn't initialize EB shared memory\n");
 		goto err_power_off;
 	}
 
-	ret = mtk_mfg_read_opp_tables(mfg);
+	ret = data->read_opp_tables(mfg);
 	if (ret) {
 		dev_err_probe(dev, ret, "Error reading OPP tables from EB\n");
 		goto err_power_off;

-- 
2.56.1

