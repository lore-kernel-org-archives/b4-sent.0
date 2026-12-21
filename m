From: Devon Openheim <devopenm@proton.me>
Date: Mon, 21 Dec 2026 18:39:38 +0100
Subject: [PATCH 1/2] clk: qcom: gcc-msm8917: fix vcodec clock parent map
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261221-b4-gcc-msm8917-venus-clks-v1-1-3ce1fb96cab8@proton.me>
References: <20261221-b4-gcc-msm8917-venus-clks-v1-0-3ce1fb96cab8@proton.me>
In-Reply-To: <20261221-b4-gcc-msm8917-venus-clks-v1-0-3ce1fb96cab8@proton.me>
To: Bjorn Andersson <andersson@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>
Cc: =?utf-8?q?Barnab=C3=A1s_Cz=C3=A9m=C3=A1n?= <barnabas.czeman@mainlining.org>, 
 linux-arm-msm@vger.kernel.org, linux-clk@vger.kernel.org, 
 Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797874787; l=2232;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=/uqFKFvmhapUbh4lvJW8fz7TewPZC0TFPSu6hO1iyS4=;
 b=SRcVJD/TleZpvqE7bAyT55r8fSwpdNJs9ZpRPMyHjHy2BeXKdhzbFQU8d+bXYL3u5hkK1v+MH
 cL3H8hs5OpODC8qTOaP4xw54bsk5QKSFim1HqQH+8f9lx/t5ahCA6p8
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Barnabás Czémán <barnabas.czeman@mainlining.org>

On MSM8937 and SDM439, msm8937_clock_override() and
sdm439_clock_override() reassign vcodec0_clk_src.parent_map to
gcc_cpp_map, which maps P_GPLL6 to selector 3 instead of selector 2 as
used by vcodec0_clk_src in gcc_xo_gpll0_gpll6_gpll4_map.

Add a dedicated gcc_vcodec0_map_msm8937 parent map with { P_GPLL6, 2 }
and matching gcc_vcodec0_data_msm8937 parent data array so GPLL6 rates
select the correct clock source for Venus.

Signed-off-by: Barnabás Czémán <barnabas.czeman@mainlining.org>
Tested-by: Devon Openheim <devopenm@proton.me>
Signed-off-by: Devon Openheim <devopenm@proton.me>
---
 drivers/clk/qcom/gcc-msm8917.c | 20 ++++++++++++++++----
 1 file changed, 16 insertions(+), 4 deletions(-)

diff --git a/drivers/clk/qcom/gcc-msm8917.c b/drivers/clk/qcom/gcc-msm8917.c
index 2f561a950..df84ddf21 100644
--- a/drivers/clk/qcom/gcc-msm8917.c
+++ b/drivers/clk/qcom/gcc-msm8917.c
@@ -749,10 +749,22 @@ static struct clk_rcg2 cpp_clk_src = {
 	}
 };
 
+static const struct parent_map gcc_vcodec0_map_msm8937[] = {
+	{ P_XO, 0 },
+	{ P_GPLL0, 1 },
+	{ P_GPLL6, 2 },
+};
+
+static const struct clk_parent_data gcc_vcodec0_data_msm8937[] = {
+	{ .index = DT_XO },
+	{ .hw = &gpll0.clkr.hw },
+	{ .hw = &gpll6.hw },
+};
+
 static struct clk_init_data vcodec0_clk_src_init_msm8937 = {
 	.name = "vcodec0_clk_src",
-	.parent_data = gcc_cpp_data,
-	.num_parents = ARRAY_SIZE(gcc_cpp_data),
+	.parent_data = gcc_vcodec0_data_msm8937,
+	.num_parents = ARRAY_SIZE(gcc_vcodec0_data_msm8937),
 	.ops = &clk_rcg2_ops,
 };
 
@@ -4101,7 +4113,7 @@ static void msm8937_clock_override(void)
 	/*
 	 * Set below clocks for use specific msm8937 parent map.
 	 */
-	vcodec0_clk_src.parent_map = gcc_cpp_map;
+	vcodec0_clk_src.parent_map = gcc_vcodec0_map_msm8937;
 	vcodec0_clk_src.clkr.hw.init = &vcodec0_clk_src_init_msm8937;
 
 	/*
@@ -4118,7 +4130,7 @@ static void msm8937_clock_override(void)
 
 static void sdm439_clock_override(void)
 {
-	vcodec0_clk_src.parent_map = gcc_cpp_map;
+	vcodec0_clk_src.parent_map = gcc_vcodec0_map_msm8937;
 	vcodec0_clk_src.clkr.hw.init = &vcodec0_clk_src_init_msm8937;
 
 	vfe0_clk_src.freq_tbl = ftbl_vfe_clk_src_msm8937;

-- 
2.56.1

