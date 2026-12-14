From: Yong Zhang <zy349931@163.com>
Date: Mon, 14 Dec 2026 18:16:24 +0800
Subject: [PATCH v4 1/2] Revert "clk: qcom: dispcc-sm8550: do not park the
 MDP RCG at probe"
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-b4-rcg-v4-v4-1-6cb064cb7c16@163.com>
References: <20261214-b4-rcg-v4-v4-0-6cb064cb7c16@163.com>
In-Reply-To: <20261214-b4-rcg-v4-v4-0-6cb064cb7c16@163.com>
To: sboyd@kernel.org, andersson@kernel.org
Cc: jbrunet+clk@baylibre.com, linux-clk@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, abelvesa@kernel.org, bmasney+clk@redhat.com, 
 Yong Zhang <zy349931@163.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797243386; l=1318;
 i=zy349931@163.com; s=20261214; h=from:subject:message-id;
 bh=l1MRVpJK1ZMwE0eCyrqcCK7kOiF3zEhBOXU1DwdPt5o=;
 b=IrvDtqO8dHbcVXjgp/GUr+44nXAZZtalfSIXkcqkLDNPfuf2QcF+xl2Id3f6TkTO9bh4qKq0f
 v8B/RKpIrUFD/jt3G9FSLBRMFzIN+7NRYcHjq1qqfTep/u+sjOrBOwF
X-Developer-Key: i=zy349931@163.com; a=ed25519;
 pk=hK76ZUNMQCDoS1asHLzFDYD4z4nK3TOXKcb30dSPTVI=
X-Endpoint-Received: by B4 Relay for zy349931@163.com/20261214 with auth_id=1867
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This reverts commit db2fdc637d820c3fcd161c1b899aecdf2d8cf218.

The no_init_park variant leaves disp_cc_mdss_mdp_clk_src running from
disp_cc_pll0 while the clock is not marked enabled.  If the display
driver probes after late_initcall_sync (for example with
CONFIG_DRM_MSM=m), clk_disable_unused_subtree() disables and resets
disp_cc_pll0; powering on mdss_gdsc later while the PLL is off can wedge
the GDSC and make display probe fail.

Park the RCG on the always-on safe source again so the parent can be
disabled safely.  The init-time timeout is handled separately.

Fixes: db2fdc637d82 ("clk: qcom: dispcc-sm8550: do not park the MDP RCG at probe")
Signed-off-by: Yong Zhang <zy349931@163.com>
---
 drivers/clk/qcom/dispcc-sm8550.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/clk/qcom/dispcc-sm8550.c b/drivers/clk/qcom/dispcc-sm8550.c
index cae4643ad..030fc7ef1 100644
--- a/drivers/clk/qcom/dispcc-sm8550.c
+++ b/drivers/clk/qcom/dispcc-sm8550.c
@@ -622,7 +622,7 @@ static struct clk_rcg2 disp_cc_mdss_mdp_clk_src = {
 		.parent_data = disp_cc_parent_data_8,
 		.num_parents = ARRAY_SIZE(disp_cc_parent_data_8),
 		.flags = CLK_SET_RATE_PARENT,
-		.ops = &clk_rcg2_shared_no_init_park_ops,
+		.ops = &clk_rcg2_shared_ops,
 	},
 };
 

-- 
2.56.1

