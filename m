From: Alexandre Rapaille <arapaille@atlr-engineering.com>
Date: Mon, 21 Dec 2026 15:19:35 +0100
Subject: [PATCH] clk: qcom: mmcc-msm8974: Parent mmss_s0_axi_clk to
 mmss_mmssnoc_axi_clk
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-mmssnoc-s0-axi-v1-1-60d7b7c6b508@atlr-engineering.com>
X-B4-Tracking: v=1; b=H4sIAHY1KWsC/yWN2wqDMBBEf0X2uQu5YCz9ldKHJG7rFowla0tA/
 Pcm+niGmTMbCGUmgVu3QaYfCy+pgr50ECefXoQ8VgajjNPGaJxnkbREFIW+MDozOjso2/d2gDr
 6ZHpyOYT3x8nyDW+Ka7O0RvBCGLJPcWrRgYnKiueFvsK+/wErEF20lwAAAA==
X-Change-ID: 20261221-mmssnoc-s0-axi-62d637035537
To: Bjorn Andersson <andersson@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>
Cc: linux-arm-msm@vger.kernel.org, linux-clk@vger.kernel.org, 
 Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>, 
 Konrad Dybcio <konradybcio@kernel.org>, 
 Alexandre Rapaille <arapaille@atlr-engineering.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797862774; l=1521;
 i=arapaille@atlr-engineering.com; s=20261118; h=from:subject:message-id;
 bh=dtixFd4a/uQsKoqUBb3RAp4jxSYdfWHeRFyaX1c3jws=;
 b=ya3b0t2bmr+JXT6kXj4UiHPY0V70caheRbj/ktFjjt+Hvrb6Ltkk1MORcaat1rA2lOnbtSbuQ
 5T2136q3CXrAKOvUa4N9AnUISbelZay8E0M5yQCKdUprcqxR+FpjHdy
X-Developer-Key: i=arapaille@atlr-engineering.com; a=ed25519;
 pk=xskH/sIiNU/aZCeGeBB1TK/AuiG3MXlX0m2wMlbMl08=
X-Endpoint-Received: by B4 Relay for arapaille@atlr-engineering.com/20261118 with auth_id=1560
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mmss_s0_axi_clk stays halted while mmss_mmssnoc_axi_clk is off, so the
multimedia NoC fails to probe:

  mmss_s0_axi_clk status stuck at 'off'

Make mmss_mmssnoc_axi_clk its parent, matching the dependency in the
downstream driver. On a Fairphone 2 the NoC now probes on 20 of 20
boots, 0 of 20 before.

Fixes: d8b212014e69 ("clk: qcom: Add support for MSM8974's multimedia clock controller (MMCC)")
Signed-off-by: Alexandre Rapaille <arapaille@atlr-engineering.com>
---
Tested on next-20261218 plus the pending smem fix [1]. msm8226 shares
these clocks and has the same downstream dependency, but is untested.

[1] https://lore.kernel.org/r/20261218-smem-msgram-device-v1-1-7866eb6a692d@atlr-engineering.com
---
 drivers/clk/qcom/mmcc-msm8974.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/clk/qcom/mmcc-msm8974.c b/drivers/clk/qcom/mmcc-msm8974.c
index f2e802cf6afc..919de28afd0f 100644
--- a/drivers/clk/qcom/mmcc-msm8974.c
+++ b/drivers/clk/qcom/mmcc-msm8974.c
@@ -2162,7 +2162,7 @@ static struct clk_branch mmss_s0_axi_clk = {
 		.hw.init = &(struct clk_init_data){
 			.name = "mmss_s0_axi_clk",
 			.parent_hws = (const struct clk_hw*[]){
-				&mmss_axi_clk_src.clkr.hw
+				&mmss_mmssnoc_axi_clk.clkr.hw
 			},
 			.num_parents = 1,
 			.ops = &clk_branch2_ops,

---
base-commit: 1c7085b7b1c1af7a491a7c8275f02acb853e4045
change-id: 20261221-mmssnoc-s0-axi-62d637035537

Best regards,
--  
Alexandre Rapaille <arapaille@atlr-engineering.com>

