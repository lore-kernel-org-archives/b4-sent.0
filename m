From: Devon Openheim <devopenm@proton.me>
Date: Mon, 21 Dec 2026 18:39:39 +0100
Subject: [PATCH 2/2] clk: qcom: gcc-msm8917: fix stuck venus0_core0 clock
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261221-b4-gcc-msm8917-venus-clks-v1-2-3ce1fb96cab8@proton.me>
References: <20261221-b4-gcc-msm8917-venus-clks-v1-0-3ce1fb96cab8@proton.me>
In-Reply-To: <20261221-b4-gcc-msm8917-venus-clks-v1-0-3ce1fb96cab8@proton.me>
To: Bjorn Andersson <andersson@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>
Cc: =?utf-8?q?Barnab=C3=A1s_Cz=C3=A9m=C3=A1n?= <barnabas.czeman@mainlining.org>, 
 linux-arm-msm@vger.kernel.org, linux-clk@vger.kernel.org, 
 Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797874787; l=1003;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=JQfp5uzyx3d85aj1PjO9pqYo0NQS0RYyMTo3JPy0l1o=;
 b=zGllVe2YnVf+G0XmkOn29nfuKaLYsXemL91QYKwX+sgtYSyvW7pokcpaoyduBeuTYapc9T7hF
 QgqSPVYfm+NA/isVhdsD1aM//yyxXQ3Intya6EY1atbW8AtaOiD3qCH
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Barnabás Czémán <barnabas.czeman@mainlining.org>

This clock can't be enable with VENUS_CORE0 GDSC turned off. But that
GDSC is under HW control so it can be turned off at any moment.
Instead of checking the dependent clock we can just vote for it to
enable later when GDSC gets turned on.

Signed-off-by: Barnabás Czémán <barnabas.czeman@mainlining.org>
Tested-by: Devon Openheim <devopenm@proton.me>
Signed-off-by: Devon Openheim <devopenm@proton.me>
---
 drivers/clk/qcom/gcc-msm8917.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/clk/qcom/gcc-msm8917.c b/drivers/clk/qcom/gcc-msm8917.c
index df84ddf21..6e0474848 100644
--- a/drivers/clk/qcom/gcc-msm8917.c
+++ b/drivers/clk/qcom/gcc-msm8917.c
@@ -3288,7 +3288,7 @@ static struct clk_branch gcc_venus0_axi_clk = {
 
 static struct clk_branch gcc_venus0_core0_vcodec0_clk = {
 	.halt_reg = 0x4c02c,
-	.halt_check = BRANCH_HALT,
+	.halt_check = BRANCH_HALT_SKIP,
 	.clkr = {
 		.enable_reg = 0x4c02c,
 		.enable_mask = BIT(0),

-- 
2.56.1

