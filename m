From: Erik Peterson <emcp@enser.io>
Date: Mon, 21 Dec 2026 07:47:12 +0000
Subject: [PATCH] clk: qcom: camcc-sm8250: Keep the GDSC clock on without
 registering it
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-b4-camcc-sm8250-gdsc-clk-v1-1-999d287f8fe5@enser.io>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/zWOTQ6CMBCFr0K6diJtKBCvYly0wwBVKaZTDYb07
 rYal9/L+9sFU3DE4lTtItDLsVt9BnmoBM7GTwRuyCxUrVqpZA+2ATQLIvDSK13DNDAC3m8gu8b
 qdtTYKRQ5/gg0uu1bfb78mJ/2ShhLX3FYwwQ2GI9zkQoePW0R/mPFNDuOa3iXgymlD+DMqPOwA
 AAA
X-Change-ID: 20261218-b4-camcc-sm8250-gdsc-clk-174b56f5c72c
To: Bjorn Andersson <andersson@kernel.org>, Stephen Boyd <sboyd@kernel.org>
Cc: Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, 
 Atanas Filipov <atanas.filipov@oss.qualcomm.com>, 
 linux-arm-msm@vger.kernel.org, linux-clk@vger.kernel.org, 
 Erik Peterson <emcp@enser.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797839265; l=3289;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=CMr2JU8n/U01m2eDMAUEm4L483UlrlrHJuuQb8PBN1I=;
 b=WYMiZ3dLUA86U088ZLhB0xmc9k7z8fIev376Sv3xRa9wHP2BHdY9WhZzxrPHbhMqjfhAaG3lL
 YQTYC8U0rBNDIpQ6hF/KzoC+qYPjJi3vQzPdrhn65d64Of/sfuhu5mN
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

cam_cc_gdsc_clk is registered as a CLK_IS_CRITICAL branch of
cam_cc_xo_clk_src, so the clock framework keeps that RCG enabled for as
long as the system runs, whether or not a camera is in use. That holds
the camera clock controller's bi_tcxo vote, which keeps CXO from being
released in system suspend.

The other camera clock controllers of this generation (sm8150, sc8180x,
sm8450, sm8550) do not register the GDSC clock. They list it in
clk_cbcrs, so qcom_branch_set_clk_en() turns it on once at probe and
nothing holds its parent. Do the same here.

Tested on a Samsung Galaxy Tab S7+ (SM8250). With the cameras off,
cam_cc_gdsc_clk is gone from clk_summary and cam_cc_xo_clk_src is no
longer enabled. With the cameras on, all three sensors bind, and the
rear and front cameras each captured 20 of 20 frames with no camss, CCI
or GDSC errors.

The code and this changelog were prepared with the help of an AI coding
assistant. The submitter has reviewed both and takes responsibility for
them.

Signed-off-by: Erik Peterson <emcp@enser.io>
---
---
 drivers/clk/qcom/camcc-sm8250.c | 29 ++++++++++-------------------
 1 file changed, 10 insertions(+), 19 deletions(-)

diff --git a/drivers/clk/qcom/camcc-sm8250.c b/drivers/clk/qcom/camcc-sm8250.c
index 21e942367621..f04991e753c2 100644
--- a/drivers/clk/qcom/camcc-sm8250.c
+++ b/drivers/clk/qcom/camcc-sm8250.c
@@ -1448,24 +1448,6 @@ static struct clk_branch cam_cc_fd_core_uar_clk = {
 	},
 };
 
-static struct clk_branch cam_cc_gdsc_clk = {
-	.halt_reg = 0xc16c,
-	.halt_check = BRANCH_HALT,
-	.clkr = {
-		.enable_reg = 0xc16c,
-		.enable_mask = BIT(0),
-		.hw.init = &(struct clk_init_data){
-			.name = "cam_cc_gdsc_clk",
-			.parent_hws = (const struct clk_hw*[]){
-				&cam_cc_xo_clk_src.clkr.hw
-			},
-			.num_parents = 1,
-			.flags = CLK_IS_CRITICAL | CLK_SET_RATE_PARENT,
-			.ops = &clk_branch2_ops,
-		},
-	},
-};
-
 static struct clk_branch cam_cc_icp_ahb_clk = {
 	.halt_reg = 0xc094,
 	.halt_check = BRANCH_HALT,
@@ -2303,7 +2285,6 @@ static struct clk_regmap *cam_cc_sm8250_clocks[] = {
 	[CAM_CC_FD_CORE_CLK] = &cam_cc_fd_core_clk.clkr,
 	[CAM_CC_FD_CORE_CLK_SRC] = &cam_cc_fd_core_clk_src.clkr,
 	[CAM_CC_FD_CORE_UAR_CLK] = &cam_cc_fd_core_uar_clk.clkr,
-	[CAM_CC_GDSC_CLK] = &cam_cc_gdsc_clk.clkr,
 	[CAM_CC_ICP_AHB_CLK] = &cam_cc_icp_ahb_clk.clkr,
 	[CAM_CC_ICP_CLK] = &cam_cc_icp_clk.clkr,
 	[CAM_CC_ICP_CLK_SRC] = &cam_cc_icp_clk_src.clkr,
@@ -2405,7 +2386,17 @@ static const struct regmap_config cam_cc_sm8250_regmap_config = {
 	.fast_io = true,
 };
 
+static const u32 cam_cc_sm8250_critical_cbcrs[] = {
+	0xc16c, /* CAM_CC_GDSC_CLK */
+};
+
+static const struct qcom_cc_driver_data cam_cc_sm8250_driver_data = {
+	.clk_cbcrs = cam_cc_sm8250_critical_cbcrs,
+	.num_clk_cbcrs = ARRAY_SIZE(cam_cc_sm8250_critical_cbcrs),
+};
+
 static const struct qcom_cc_desc cam_cc_sm8250_desc = {
+	.driver_data = &cam_cc_sm8250_driver_data,
 	.config = &cam_cc_sm8250_regmap_config,
 	.clks = cam_cc_sm8250_clocks,
 	.num_clks = ARRAY_SIZE(cam_cc_sm8250_clocks),

---
base-commit: 1c7085b7b1c1af7a491a7c8275f02acb853e4045
change-id: 20261218-b4-camcc-sm8250-gdsc-clk-174b56f5c72c

Best regards,
--  
Erik Peterson <emcp@enser.io>

