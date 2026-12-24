From: Devon Openheim <devopenm@proton.me>
Date: Thu, 24 Dec 2026 08:50:21 +0100
Subject: [PATCH v3 4/6] media: venus: add MSM8937 resources
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-b4-msm8937-venus-v3-4-9e01cb0176b4@proton.me>
References: <20261224-b4-msm8937-venus-v3-0-9e01cb0176b4@proton.me>
In-Reply-To: <20261224-b4-msm8937-venus-v3-0-9e01cb0176b4@proton.me>
To: Bryan O'Donoghue <bod@kernel.org>, 
 Vikash Garodia <vikash.garodia@oss.qualcomm.com>, 
 Dikshita Agarwal <dikshita.agarwal@oss.qualcomm.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: linux-media@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 =?utf-8?q?Barnab=C3=A1s_Cz=C3=A9m=C3=A1n?= <barnabas.czeman@mainlining.org>, 
 Devon Openheim <devopenm@proton.me>, 
 Bryan O'Donoghue <bryan.odonoghue@linaro.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798098618; l=4188;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=vSQ6UqPoMMf+OovN9RZNfj9Tn7FCjTalU6EfnErn3TU=;
 b=tntuTSeWQ1O1SHdHatu+7Yo9s1yFrm2GpgsV3nluOA2MbbmNvKyivMaFeJoqrg8CTiqDY8bsa
 LO6YMDrGiMIBjpkfo2AYw2oJ3nri6hWw2tLuTE5fiUCypssseC8ZR6O
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add MSM8937 frequency table matching ftbl_vcodec0_clk_src_msm8937 with
worst-case encoding loads derived as floor(freq / 2316) from downstream
qcom,profile-enc (cycles-per-mb = 2316), downstream bandwidth tables for
encode and decode sorted descending with 10-bit columns zeroed (10-bit
is unsupported on MSM8937), and msm8937_res using HFI_VERSION_3XX, the
cx OPP power domain, and qcom/venus-3.0/venus.mbn, then register
qcom,msm8937-venus in venus_dt_match[].

Reviewed-by: Bryan O'Donoghue <bryan.odonoghue@linaro.org>
Signed-off-by: Devon Openheim <devopenm@proton.me>
---
 drivers/media/platform/qcom/venus/core.c | 68 ++++++++++++++++++++++++++++++++
 1 file changed, 68 insertions(+)

diff --git a/drivers/media/platform/qcom/venus/core.c b/drivers/media/platform/qcom/venus/core.c
index ad10d9746..ac27ff209 100644
--- a/drivers/media/platform/qcom/venus/core.c
+++ b/drivers/media/platform/qcom/venus/core.c
@@ -753,6 +753,73 @@ static const struct venus_resources msm8916_res = {
 	.enc_nodename = "video-encoder",
 };
 
+/*
+ * Loads derived from downstream qcom,profile-enc (worst case: 2316 cycles/mb)
+ * as floor(freq / 2316); higher loads clamp to table[0].freq (360 MHz).
+ */
+static const struct freq_tbl msm8937_freq_table[] = {
+	{ 155440, 360000000 },
+	{ 138169, 320000000 },
+	{ 133234, 308571428 },
+	{ 103626, 240000000 },
+	{  71740, 166150000 },
+};
+
+static const struct bw_tbl msm8937_bw_table_enc[] = {
+	{ 244800, 841000, 0, 0, 0 },	/* 1080p @ 30 */
+	{ 216000, 740000, 0, 0, 0 },	/* 720p @ 60 */
+	{ 194400, 680000, 0, 0, 0 },	/* FWVGA @ 120 */
+	{ 144000, 496000, 0, 0, 0 },	/* VGA @ 120 */
+	{ 108000, 370000, 0, 0, 0 },	/* 720p @ 30 */
+	{  97200, 340000, 0, 0, 0 },	/* FWVGA @ 60 */
+	{  72000, 248000, 0, 0, 0 },	/* VGA @ 60 */
+	{  48600, 170000, 0, 0, 0 },	/* FWVGA @ 30 */
+	{  36000, 124000, 0, 0, 0 },	/* VGA @ 30 */
+	{  18000,  70000, 0, 0, 0 },	/* QVGA @ 60 */
+	{   9000,  35000, 0, 0, 0 },	/* QVGA @ 30 */
+};
+
+static const struct bw_tbl msm8937_bw_table_dec[] = {
+	{ 244800, 605000, 0, 0, 0 },	/* 1080p @ 30 */
+	{ 216000, 540000, 0, 0, 0 },	/* 720p @ 60 */
+	{ 194400, 484000, 0, 0, 0 },	/* FWVGA @ 120 */
+	{ 144000, 360000, 0, 0, 0 },	/* VGA @ 120 */
+	{ 108000, 270000, 0, 0, 0 },	/* 720p @ 30 */
+	{  97200, 242000, 0, 0, 0 },	/* FWVGA @ 60 */
+	{  72000, 180000, 0, 0, 0 },	/* VGA @ 60 */
+	{  48600, 121000, 0, 0, 0 },	/* FWVGA @ 30 */
+	{  36000,  90000, 0, 0, 0 },	/* VGA @ 30 */
+	{  18000,  45000, 0, 0, 0 },	/* HVGA @ 30 */
+};
+
+static const struct venus_resources msm8937_res = {
+	.freq_tbl = msm8937_freq_table,
+	.freq_tbl_size = ARRAY_SIZE(msm8937_freq_table),
+	.reg_tbl = msm8916_reg_preset,
+	.reg_tbl_size = ARRAY_SIZE(msm8916_reg_preset),
+	.bw_tbl_enc = msm8937_bw_table_enc,
+	.bw_tbl_enc_size = ARRAY_SIZE(msm8937_bw_table_enc),
+	.bw_tbl_dec = msm8937_bw_table_dec,
+	.bw_tbl_dec_size = ARRAY_SIZE(msm8937_bw_table_dec),
+	.clks = { "core", "iface", "bus", },
+	.clks_num = 3,
+	.vcodec_clks = { "vcodec0_core" },
+	.vcodec_clks_num = 1,
+	.vcodec_pmdomains = (const char *[]) { "venus", "vcodec0" },
+	.vcodec_pmdomains_num = 2,
+	.opp_pmdomain = (const char *[]) { "cx" },
+	.opp_pmdomain_num = 1,
+	.max_load = 352800, /* 1080p@30 + 720p@30 */
+	.hfi_version = HFI_VERSION_3XX,
+	.vmem_id = VIDC_RESOURCE_NONE,
+	.vmem_size = 0,
+	.vmem_addr = 0,
+	.dma_mask = 0xddc00000 - 1,
+	.fwname = "qcom/venus-3.0/venus.mbn",
+	.dec_nodename = "video-decoder",
+	.enc_nodename = "video-encoder",
+};
+
 static const struct freq_tbl msm8939_freq_table[] = {
 	{ 489600, 266670000 },	/* 1080p @ 60 */
 	{ 244800, 133330000 },	/* 1080p @ 30 */
@@ -1232,6 +1299,7 @@ static const struct venus_resources qcm2290_res = {
 
 static const struct of_device_id venus_dt_match[] = {
 	{ .compatible = "qcom,msm8916-venus", .data = &msm8916_res, },
+	{ .compatible = "qcom,msm8937-venus", .data = &msm8937_res, },
 	{ .compatible = "qcom,msm8939-venus", .data = &msm8939_res, },
 	{ .compatible = "qcom,msm8996-venus", .data = &msm8996_res, },
 	{ .compatible = "qcom,msm8998-venus", .data = &msm8998_res, },

-- 
2.56.1

