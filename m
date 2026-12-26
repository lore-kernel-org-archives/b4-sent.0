From: Bin Kong <0x200kb@gmail.com>
Date: Sun, 27 Dec 2026 02:03:34 +0800
Subject: [PATCH 1/2] clk: qcom: clk-rcg: Bypass pre-divider in
 clk_rcg_bypass2_set_rate()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-lumia-03-clk-rcg-dsi-v1-1-92ddf380ee8b@gmail.com>
References: <20261227-lumia-03-clk-rcg-dsi-v1-0-92ddf380ee8b@gmail.com>
In-Reply-To: <20261227-lumia-03-clk-rcg-dsi-v1-0-92ddf380ee8b@gmail.com>
To: Jerome Brunet <jbrunet+clk@baylibre.com>, 
 Brian Masney <bmasney+clk@redhat.com>, 
 Bjorn Andersson <andersson@kernel.org>, Stephen Boyd <sboyd@kernel.org>
Cc: linux-kernel@vger.kernel.org, Abel Vesa <abelvesa@kernel.org>, 
 linux-clk@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 stable@vger.kernel.org, Bin Kong <0x200kb@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798308215; l=1429;
 i=0x200kb@gmail.com; s=lumia-b4; h=from:subject:message-id;
 bh=u98uxoarE2NG+UmDh6Tbmln22GntR1HJ0geTljME77s=;
 b=lseitv+yuPUGO3XBSD0hoN/8H2MYW8I9ecoUrRSDiju3b28g4dbPaeB0pJ+bN3Xcm32dnUVYX
 9Jw5Xo7L93RCpeyZugQH+Q8iCuvAJHzTCn+D3XkeysRZ9NetXAZAe8V
X-Developer-Key: i=0x200kb@gmail.com; a=ed25519;
 pk=JxrXstI7t0Ch0PtgQy9T7B6frkqCxfLPD8H4RK9kxxU=
X-Endpoint-Received: by B4 Relay for 0x200kb@gmail.com/lumia-b4 with auth_id=1779
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

clk_rcg_bypass2_determine_rate() sets req->rate equal to the parent
rate, assuming the RCG pre-divider is bypassed (divide by 1). However,
clk_rcg_bypass2_set_rate() reads back the pre-divider currently latched
in NS and writes it back unchanged.

If boot firmware leaves a non-unit pre-divider configured (for example,
/8 left by Lumia UEFI on MSM8960 dsi1_byte_clk), the clock continues to
run at a fraction of the requested rate while the clock framework
believes it runs at the full parent rate.

Set f.pre_div = 1 in clk_rcg_bypass2_set_rate() so the programmed divider
matches clk_rcg_bypass2_determine_rate().

Tested on Nokia Lumia 1020 (MSM8960 DSI0 command-mode display).

Fixes: d8aa2beed870 ("clk: qcom: clk-rcg: Add customized clk_ops for DSI RCGs")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Kong <0x200kb@gmail.com>
---
 drivers/clk/qcom/clk-rcg.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/clk/qcom/clk-rcg.c b/drivers/clk/qcom/clk-rcg.c
index 1664101e8..4c47e8b85 100644
--- a/drivers/clk/qcom/clk-rcg.c
+++ b/drivers/clk/qcom/clk-rcg.c
@@ -572,7 +572,7 @@ static int clk_rcg_bypass2_set_rate(struct clk_hw *hw, unsigned long rate,
 		return ret;
 
 	src = ns_to_src(&rcg->s, ns);
-	f.pre_div = ns_to_pre_div(&rcg->p, ns) + 1;
+	f.pre_div = 1;
 
 	for (i = 0; i < num_parents; i++) {
 		if (src == rcg->s.parent_map[i].cfg) {

-- 
2.52.1

