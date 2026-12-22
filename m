From: Devon Openheim <devopenm@proton.me>
Date: Tue, 22 Dec 2026 07:46:51 +0100
Subject: [PATCH 2/3] media: venus: add MSM8937 resources
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-b4-msm8937-venus-v1-2-269c86b48b28@proton.me>
References: <20261222-b4-msm8937-venus-v1-0-269c86b48b28@proton.me>
In-Reply-To: <20261222-b4-msm8937-venus-v1-0-269c86b48b28@proton.me>
To: Bryan O'Donoghue <bod@kernel.org>, 
 Vikash Garodia <vikash.garodia@oss.qualcomm.com>, 
 Dikshita Agarwal <dikshita.agarwal@oss.qualcomm.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: linux-media@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797922010; l=3196;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=q6ADNBSoYHdOHHXF/7xDKbTUI2+prNGeNcwV8n0Jeo0=;
 b=Yf4x/yAKg9KP30Oaix6QPlyBYZ46C+gprVqeFr1sHE0lZti++VDtgeDh/3cwaYXEztpt7HnTX
 Ku3SNZWoh11CQVToUpOMJevqmatTop1f9aAMj8bhVmon/3MW3WJ4Mir
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add MSM8937 frequency table matching ftbl_vcodec0_clk_src_msm8937,
bandwidth tables modeled on mainline qcm2290 (1080p@30 + 720p@30 class),
and msm8937_res using HFI_VERSION_3XX and qcom/venus-3.0/venus.mbn, then
register qcom,msm8937-venus in venus_dt_match[].

Signed-off-by: Devon Openheim <devopenm@proton.me>
---
 drivers/media/platform/qcom/venus/core.c | 49 ++++++++++++++++++++++++++++++++
 1 file changed, 49 insertions(+)

diff --git a/drivers/media/platform/qcom/venus/core.c b/drivers/media/platform/qcom/venus/core.c
index ad10d9746..6d877d148 100644
--- a/drivers/media/platform/qcom/venus/core.c
+++ b/drivers/media/platform/qcom/venus/core.c
@@ -753,6 +753,54 @@ static const struct venus_resources msm8916_res = {
 	.enc_nodename = "video-encoder",
 };
 
+static const struct freq_tbl msm8937_freq_table[] = {
+	{ 352800, 360000000 },	/* 1080p @ 30 + 720p @ 30 */
+	{ 244800, 320000000 },	/* 1080p @ 30 */
+	{ 216000, 308571428 },	/* 720p @ 60 */
+	{ 108000, 240000000 },	/* 720p @ 30 */
+	{  36000, 166150000 },	/* VGA @ 30 */
+};
+
+static const struct bw_tbl msm8937_bw_table_enc[] = {
+	{ 352800, 396000, 0, 0, 0 },	/* 1080p @ 30 + 720p @ 30 */
+	{ 244800, 275000, 0, 0, 0 },	/* 1080p @ 30 */
+	{ 216000, 242000, 0, 0, 0 },	/* 720p @ 60 */
+	{ 108000, 121000, 0, 0, 0 },	/* 720p @ 30 */
+};
+
+static const struct bw_tbl msm8937_bw_table_dec[] = {
+	{ 352800, 597000, 0, 746000, 0 },	/* 1080p @ 30 + 720p @ 30 */
+	{ 244800, 413000, 0, 516000, 0 },	/* 1080p @ 30 */
+	{ 216000, 364000, 0, 454000, 0 },	/* 720p @ 60 */
+	{ 108000, 182000, 0, 227000, 0 },	/* 720p @ 30 */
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
@@ -1232,6 +1280,7 @@ static const struct venus_resources qcm2290_res = {
 
 static const struct of_device_id venus_dt_match[] = {
 	{ .compatible = "qcom,msm8916-venus", .data = &msm8916_res, },
+	{ .compatible = "qcom,msm8937-venus", .data = &msm8937_res, },
 	{ .compatible = "qcom,msm8939-venus", .data = &msm8939_res, },
 	{ .compatible = "qcom,msm8996-venus", .data = &msm8996_res, },
 	{ .compatible = "qcom,msm8998-venus", .data = &msm8998_res, },

-- 
2.56.1

