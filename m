From: Muzaffer Kadir <muzafferkadir@mainlining.org>
Date: Wed, 23 Dec 2026 00:08:03 +0300
Subject: [PATCH v2 08/10] media: qcom: camss: Add MSM8952 resources
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-msm8952-camss-support-v2-8-840b98d8183a@mainlining.org>
References: <20261223-msm8952-camss-support-v2-0-840b98d8183a@mainlining.org>
In-Reply-To: <20261223-msm8952-camss-support-v2-0-840b98d8183a@mainlining.org>
To: Loic Poulain <loic.poulain@oss.qualcomm.com>, 
 Robert Foss <rfoss@kernel.org>, Andi Shyti <andi.shyti@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Bryan O'Donoghue <bryan.odonoghue@linaro.org>, 
 Vladimir Zapolskiy <vladimir.zapolskiy@linaro.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Bryan O'Donoghue <bod@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, linux-i2c@vger.kernel.org, 
 phone-devel@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-media@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Muzaffer Kadir <muzafferkadir@mainlining.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797973819; l=10059;
 i=muzafferkadir@mainlining.org; s=20260816; h=from:subject:message-id;
 bh=5wGZOlPX9+MhbfQJ9xwAtYINu47SdZEibLM4a7iUYUM=;
 b=51/GkAUMyhjeUTQe7nB4lTwPVyZJyER05yKY+pqSpHISLDvNfrfeCeL1JJAEkDYqYTbo3bvWX
 B/+/4qqf6ZgBgKW2br6iUmTjx+UttAu45RlXPxxZ9HrMdjLDVKD41kU
X-Developer-Key: i=muzafferkadir@mainlining.org; a=ed25519;
 pk=4zkv4suQ3cYcO4Z7CrV8JSSjEGLBGepUtvQCFjgnYIU=
X-Endpoint-Received: by B4 Relay for muzafferkadir@mainlining.org/20260816 with auth_id=954
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This commit describes the hardware layout for the MSM8952
for the following hardware blocks:

- 2 x VFE, 3 RDI per VFE
- 3 x CSID
- 2 x CSI PHY

Signed-off-by: Muzaffer Kadir <muzafferkadir@mainlining.org>
---
 drivers/media/platform/qcom/camss/camss-csiphy.c |   1 +
 drivers/media/platform/qcom/camss/camss-ispif.c  |   7 +-
 drivers/media/platform/qcom/camss/camss-vfe.c    |   1 +
 drivers/media/platform/qcom/camss/camss.c        | 190 +++++++++++++++++++++++
 drivers/media/platform/qcom/camss/camss.h        |   1 +
 5 files changed, 198 insertions(+), 2 deletions(-)

diff --git a/drivers/media/platform/qcom/camss/camss-csiphy.c b/drivers/media/platform/qcom/camss/camss-csiphy.c
index 59c0a9876fb9..4be905d24cdd 100644
--- a/drivers/media/platform/qcom/camss/camss-csiphy.c
+++ b/drivers/media/platform/qcom/camss/camss-csiphy.c
@@ -693,6 +693,7 @@ int msm_csiphy_subdev_init_legacy(struct camss *camss,
 
 	if (camss->res->version == CAMSS_8x16 ||
 	    camss->res->version == CAMSS_8x39 ||
+	    camss->res->version == CAMSS_8x52 ||
 	    camss->res->version == CAMSS_8x53 ||
 	    camss->res->version == CAMSS_8x96) {
 		csiphy->base_clk_mux =
diff --git a/drivers/media/platform/qcom/camss/camss-ispif.c b/drivers/media/platform/qcom/camss/camss-ispif.c
index 4f08c6de43c6..a7d2092c819d 100644
--- a/drivers/media/platform/qcom/camss/camss-ispif.c
+++ b/drivers/media/platform/qcom/camss/camss-ispif.c
@@ -1113,7 +1113,8 @@ int msm_ispif_subdev_init(struct camss *camss,
 	/* Number of ISPIF lines - same as number of CSID hardware modules */
 	if (camss->res->version == CAMSS_8x16)
 		ispif->line_num = 2;
-	else if (camss->res->version == CAMSS_8x39)
+	else if (camss->res->version == CAMSS_8x39 ||
+		 camss->res->version == CAMSS_8x52)
 		ispif->line_num = 3;
 	else if (camss->res->version == CAMSS_8x96 ||
 		 camss->res->version == CAMSS_8x53 ||
@@ -1131,7 +1132,8 @@ int msm_ispif_subdev_init(struct camss *camss,
 		ispif->line[i].id = i;
 
 		if (camss->res->version == CAMSS_8x16 ||
-		    camss->res->version == CAMSS_8x39) {
+		    camss->res->version == CAMSS_8x39 ||
+		    camss->res->version == CAMSS_8x52) {
 			ispif->line[i].formats = ispif_formats_8x16;
 			ispif->line[i].nformats =
 					ARRAY_SIZE(ispif_formats_8x16);
@@ -1170,6 +1172,7 @@ int msm_ispif_subdev_init(struct camss *camss,
 		ret = devm_request_irq(dev, ispif->irq, ispif_isr_8x16,
 			       IRQF_TRIGGER_RISING, ispif->irq_name, ispif);
 	else if (camss->res->version == CAMSS_8x96 ||
+		 camss->res->version == CAMSS_8x52 ||
 		 camss->res->version == CAMSS_8x53 ||
 		 camss->res->version == CAMSS_660)
 		ret = devm_request_irq(dev, ispif->irq, ispif_isr_8x96,
diff --git a/drivers/media/platform/qcom/camss/camss-vfe.c b/drivers/media/platform/qcom/camss/camss-vfe.c
index 3225174c063e..922de665ef96 100644
--- a/drivers/media/platform/qcom/camss/camss-vfe.c
+++ b/drivers/media/platform/qcom/camss/camss-vfe.c
@@ -291,6 +291,7 @@ static u32 vfe_src_pad_code(struct vfe_line *line, u32 sink_code,
 	switch (vfe->camss->res->version) {
 	case CAMSS_8x16:
 	case CAMSS_8x39:
+	case CAMSS_8x52:
 	case CAMSS_8x53:
 		switch (sink_code) {
 		case MEDIA_BUS_FMT_YUYV8_1X16:
diff --git a/drivers/media/platform/qcom/camss/camss.c b/drivers/media/platform/qcom/camss/camss.c
index ea746dfca506..68dca71083d6 100644
--- a/drivers/media/platform/qcom/camss/camss.c
+++ b/drivers/media/platform/qcom/camss/camss.c
@@ -536,6 +536,182 @@ static const struct camss_subdev_resources vfe_res_8x39[] = {
 	}
 };
 
+static const struct camss_subdev_resources csiphy_res_8x52[] = {
+	/* CSIPHY0 */
+	{
+		.regulators = {
+			{ .supply = "vdda", .init_load_uA = 40000 }
+		},
+		.clock = { "ispif_ahb", "csiphy0_timer" },
+		.clock_rate = { { 0 },
+				{ 100000000, 160000000, 200000000 } },
+		.reg = { "csiphy0", "csiphy0_clk_mux" },
+		.interrupt = { "csiphy0" },
+		.csiphy = {
+			.id = 0,
+			.hw_ops = &csiphy_ops_2ph_1_0,
+			.formats = &csiphy_formats_8x16
+		}
+	},
+
+	/* CSIPHY1 */
+	{
+		.regulators = {
+			{ .supply = "vdda", .init_load_uA = 40000 }
+		},
+		.clock = { "ispif_ahb", "csiphy1_timer" },
+		.clock_rate = { { 0 },
+				{ 100000000, 160000000, 200000000 } },
+		.reg = { "csiphy1", "csiphy1_clk_mux" },
+		.interrupt = { "csiphy1" },
+		.csiphy = {
+			.id = 1,
+			.hw_ops = &csiphy_ops_2ph_1_0,
+			.formats = &csiphy_formats_8x16
+		}
+	}
+};
+
+static const struct camss_subdev_resources csid_res_8x52[] = {
+	/* CSID0 */
+	{
+		.regulators = {},
+		.clock = { "ispif_ahb", "csi0_ahb",
+			   "csi0", "csi0_phy", "csi0_pix", "csi0_rdi" },
+		.clock_rate = { { 61540000 },
+				{ 0 },
+				{ 100000000, 160000000, 200000000 },
+				{ 0 },
+				{ 0 },
+				{ 0 } },
+		.reg = { "csid0" },
+		.interrupt = { "csid0" },
+		.csid = {
+			.id = 0,
+			.hw_ops = &csid_ops_4_1,
+			.parent_dev_ops = &vfe_parent_dev_ops,
+			.formats = &csid_formats_4_1
+		}
+	},
+
+	/* CSID1 */
+	{
+		.regulators = {},
+		.clock = { "ispif_ahb", "csi1_ahb",
+			   "csi1", "csi1_phy", "csi1_pix", "csi1_rdi" },
+		.clock_rate = { { 61540000 },
+				{ 0 },
+				{ 100000000, 160000000, 200000000 },
+				{ 0 },
+				{ 0 },
+				{ 0 } },
+		.reg = { "csid1" },
+		.interrupt = { "csid1" },
+		.csid = {
+			.id = 1,
+			.hw_ops = &csid_ops_4_1,
+			.parent_dev_ops = &vfe_parent_dev_ops,
+			.formats = &csid_formats_4_1
+		}
+	},
+
+	/* CSID2 */
+	{
+		.regulators = {},
+		.clock = { "ispif_ahb", "csi2_ahb",
+			   "csi2", "csi2_phy", "csi2_pix", "csi2_rdi" },
+		.clock_rate = { { 61540000 },
+				{ 0 },
+				{ 100000000, 160000000, 200000000 },
+				{ 0 },
+				{ 0 },
+				{ 0 } },
+		.reg = { "csid2" },
+		.interrupt = { "csid2" },
+		.csid = {
+			.id = 2,
+			.hw_ops = &csid_ops_4_1,
+			.parent_dev_ops = &vfe_parent_dev_ops,
+			.formats = &csid_formats_4_1
+		}
+	},
+};
+
+static const struct camss_subdev_resources ispif_res_8x52 = {
+	/* ISPIF */
+	.clock = { "ispif_ahb",
+		   "csi0", "csi0_pix", "csi0_rdi",
+		   "csi1", "csi1_pix", "csi1_rdi",
+		   "csi2", "csi2_pix", "csi2_rdi" },
+	.clock_for_reset = { "vfe0", "csi_vfe0",
+				"vfe1", "csi_vfe1" },
+	.reg = { "ispif", "csi_clk_mux" },
+	.interrupt = { "ispif" },
+};
+
+static const struct camss_subdev_resources vfe_res_8x52[] = {
+	/* VFE0 */
+	{
+		.regulators = {},
+		.clock = { "ispif_ahb", "vfe0", "csi_vfe0",
+			   "vfe0_ahb", "vfe0_axi" },
+		.clock_rate = { { 0 },
+				{ 50000000, 80000000, 100000000, 133330000,
+				  160000000, 177780000, 200000000, 266670000,
+				  308570000, 320000000, 360000000 },
+				{ 0 },
+				{ 0 },
+				{ 0 } },
+		.reg = { "vfe0" },
+		.interrupt = { "vfe0" },
+		.vfe = {
+			.line_num = 3,
+			.has_pd = true,
+			.pd_name = "vfe0",
+			.has_vbif = true,
+			.vbif_name = "vfe0_vbif",
+			.num_vbif_settings = 1,
+			.vbif_settings = (const struct vbif_setting[]) {
+				{ VBIF_ROUND_ROBIN_QOS_ARB, 0x3 },
+			},
+			.has_ds = true,
+			.hw_ops = &vfe_ops_4_1,
+			.formats_rdi = &vfe_formats_rdi_8x16,
+			.formats_pix = &vfe_formats_pix_8x16
+		}
+	},
+	/* VFE1 */
+	{
+		.regulators = {},
+		.clock = { "ispif_ahb", "vfe1", "csi_vfe1",
+			   "vfe1_ahb", "vfe1_axi" },
+		.clock_rate = { { 0 },
+				{ 50000000, 80000000, 100000000, 133330000,
+				  160000000, 177780000, 200000000, 266670000,
+				  308570000, 320000000, 360000000 },
+				{ 0 },
+				{ 0 },
+				{ 0 } },
+		.reg = { "vfe1" },
+		.interrupt = { "vfe1" },
+		.vfe = {
+			.line_num = 3,
+			.has_pd = true,
+			.pd_name = "vfe1",
+			.has_vbif = true,
+			.vbif_name = "vfe1_vbif",
+			.num_vbif_settings = 1,
+			.vbif_settings = (const struct vbif_setting[]) {
+				{ VBIF_ROUND_ROBIN_QOS_ARB, 0x3 },
+			},
+			.has_ds = true,
+			.hw_ops = &vfe_ops_4_1,
+			.formats_rdi = &vfe_formats_rdi_8x16,
+			.formats_pix = &vfe_formats_pix_8x16
+		}
+	}
+};
+
 static const struct camss_subdev_resources csid_res_8x53[] = {
 	/* CSID0 */
 	{
@@ -6055,6 +6231,7 @@ static int camss_probe(struct platform_device *pdev)
 
 	if (camss->res->version == CAMSS_8x16 ||
 	    camss->res->version == CAMSS_8x39 ||
+	    camss->res->version == CAMSS_8x52 ||
 	    camss->res->version == CAMSS_8x53 ||
 	    camss->res->version == CAMSS_8x96) {
 		camss->ispif = devm_kzalloc_objs(dev, *camss->ispif, 1);
@@ -6235,6 +6412,18 @@ static const struct camss_resources msm8939_resources = {
 	.vfe_num = ARRAY_SIZE(vfe_res_8x39),
 };
 
+static const struct camss_resources msm8952_resources = {
+	.version = CAMSS_8x52,
+	.pm_clks = { "top_ahb", "ahb" },
+	.csiphy_res = csiphy_res_8x52,
+	.csid_res = csid_res_8x52,
+	.ispif_res = &ispif_res_8x52,
+	.vfe_res = vfe_res_8x52,
+	.csiphy_num = ARRAY_SIZE(csiphy_res_8x52),
+	.csid_num = ARRAY_SIZE(csid_res_8x52),
+	.vfe_num = ARRAY_SIZE(vfe_res_8x52),
+};
+
 static const struct camss_resources msm8953_resources = {
 	.version = CAMSS_8x53,
 	.icc_res = icc_res_8x53,
@@ -6471,6 +6660,7 @@ static const struct of_device_id camss_dt_match[] = {
 	{ .compatible = "qcom,kaanapali-camss", .data = &kaanapali_resources },
 	{ .compatible = "qcom,msm8916-camss", .data = &msm8916_resources },
 	{ .compatible = "qcom,msm8939-camss", .data = &msm8939_resources },
+	{ .compatible = "qcom,msm8952-camss", .data = &msm8952_resources },
 	{ .compatible = "qcom,msm8953-camss", .data = &msm8953_resources },
 	{ .compatible = "qcom,msm8996-camss", .data = &msm8996_resources },
 	{ .compatible = "qcom,qcm2290-camss", .data = &qcm2290_resources },
diff --git a/drivers/media/platform/qcom/camss/camss.h b/drivers/media/platform/qcom/camss/camss.h
index 734023839abe..e1dc9f719f07 100644
--- a/drivers/media/platform/qcom/camss/camss.h
+++ b/drivers/media/platform/qcom/camss/camss.h
@@ -88,6 +88,7 @@ enum camss_version {
 	CAMSS_7280,
 	CAMSS_8x16,
 	CAMSS_8x39,
+	CAMSS_8x52,
 	CAMSS_8x53,
 	CAMSS_8x96,
 	CAMSS_8250,

-- 
2.56.1

