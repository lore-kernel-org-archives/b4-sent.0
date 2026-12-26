From: Bin Kong <0x200kb@gmail.com>
Date: Sun, 27 Dec 2026 02:20:53 +0800
Subject: [PATCH v2] clk: qcom: clk-rcg: Bypass pre-divider in
 clk_rcg_bypass2_set_rate()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-lumia-03-clk-rcg-dsi-v2-1-d64c12aca35a@gmail.com>
X-B4-Tracking: v=1; b=H4sIAIQFMGsC/3WNyw6CMBBFf4XM2jFtiQKu/A/Doo8pjPIwLRAN4
 d8FdOvyJPeeM0OkwBThkswQaOLIfbeCOiRga91VhOxWBiXUWSqRYTO2rFGkaJsHBluhi4zekRG
 ZkcXJa1ivz0CeX7v2Vn45juZOdthc26LmOPThvXcnue1+CfUnMUkUWCjnfJoLotxcq1Zzc7R9C
 +WyLB9nwNM1ygAAAA==
X-Change-ID: 20261207-lumia-03-clk-rcg-dsi-fdeb07b195fa
To: Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, 
 Bjorn Andersson <andersson@kernel.org>
Cc: linux-clk@vger.kernel.org, Abel Vesa <abelvesa@kernel.org>, 
 linux-kernel@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 stable@vger.kernel.org, Bin Kong <0x200kb@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798309254; l=2390;
 i=0x200kb@gmail.com; s=lumia-b4; h=from:subject:message-id;
 bh=kgoIm4Kg7MIYFEUU7TMtogmw52MExtXXl1geZCpvFE8=;
 b=8q9h8woLzXnRe+NGF/vJroCBOEM+jU6D8wrTJgxdeugMOUe93iIVMWR6uQOoDM0ZIHRNP258u
 0K9x8sdhcvRBX91wKXZnvai6Wm1nHy7/qW6rQJ1eBihXYjonIf91FQW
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
Base: linux-next (next-20261221)

Tool disclosure: an AI coding assistant assisted with investigating the
bootloader pre-divider bug and drafting this patch; the fix was verified
on real MSM8960 hardware (Nokia Lumia 1020 RM-875) running Linux 6.12
and rebased onto linux-next (next-20261221).
---
Changes in v2:
- Drop patch 2 ("clk: qcom: clk-rcg: Round up divider in clk_rcg_esc ops")
  after review pointed out that both clk_rcg_esc_determine_rate() /
  clk_rcg_recalc_rate() and the sole caller dsi_calc_clk_rate_v2() use
  truncating division, so switching clk_rcg_esc_* to DIV_ROUND_UP()
  inflates the divider on non-exact rates and fails at pre_div_max.
- Keep patch 1 unchanged.
- Link to v1: https://patch.msgid.link/20261227-lumia-03-clk-rcg-dsi-v1-0-92ddf380ee8b@gmail.com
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

---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261207-lumia-03-clk-rcg-dsi-fdeb07b195fa

Best regards,
--  
Bin Kong <0x200kb@gmail.com>

