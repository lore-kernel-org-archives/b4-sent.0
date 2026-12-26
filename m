From: Bin Kong <0x200kb@gmail.com>
Date: Sun, 27 Dec 2026 02:03:35 +0800
Subject: [PATCH 2/2] clk: qcom: clk-rcg: Round up divider in clk_rcg_esc
 ops
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-lumia-03-clk-rcg-dsi-v1-2-92ddf380ee8b@gmail.com>
References: <20261227-lumia-03-clk-rcg-dsi-v1-0-92ddf380ee8b@gmail.com>
In-Reply-To: <20261227-lumia-03-clk-rcg-dsi-v1-0-92ddf380ee8b@gmail.com>
To: Jerome Brunet <jbrunet+clk@baylibre.com>, 
 Brian Masney <bmasney+clk@redhat.com>, 
 Bjorn Andersson <andersson@kernel.org>, Stephen Boyd <sboyd@kernel.org>
Cc: linux-kernel@vger.kernel.org, Abel Vesa <abelvesa@kernel.org>, 
 linux-clk@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 stable@vger.kernel.org, Bin Kong <0x200kb@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798308215; l=1494;
 i=0x200kb@gmail.com; s=lumia-b4; h=from:subject:message-id;
 bh=ksIyWC/nSZXITe69k45Wfk3iXxm6TbGM3L03PYR/vDU=;
 b=FA49STEQkvhHr+kivi28PlsLvflPDzgAfOPJ+T0ZL5vJyl02tSQ1VDNV/eVBxHfaqeVKv7Kkx
 0OziXMqAGF+DLJTw9Lo3by8QI2Oysp3zWu5M2E7+gZnCAm4nWcUPhLy
X-Developer-Key: i=0x200kb@gmail.com; a=ed25519;
 pk=JxrXstI7t0Ch0PtgQy9T7B6frkqCxfLPD8H4RK9kxxU=
X-Endpoint-Received: by B4 Relay for 0x200kb@gmail.com/lumia-b4 with auth_id=1779
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

clk_rcg_esc_determine_rate() and clk_rcg_esc_set_rate() compute the
pre-divider using truncating division (src_rate / rate). When the parent
rate is not an integer multiple of the requested escape rate, the
resulting divider is too small and produces an escape clock above the
requested rate, violating the 20 MHz MIPI DSI LP escape clock limit.

Use DIV_ROUND_UP() in both functions so the resulting clock stays at or
below the requested rate.

Tested on Nokia Lumia 1020 (MSM8960 DSI0 command-mode display).

Fixes: d8aa2beed870 ("clk: qcom: clk-rcg: Add customized clk_ops for DSI RCGs")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Kong <0x200kb@gmail.com>
---
 drivers/clk/qcom/clk-rcg.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/drivers/clk/qcom/clk-rcg.c b/drivers/clk/qcom/clk-rcg.c
index 4c47e8b85..97d9c0077 100644
--- a/drivers/clk/qcom/clk-rcg.c
+++ b/drivers/clk/qcom/clk-rcg.c
@@ -691,7 +691,7 @@ static int clk_rcg_esc_determine_rate(struct clk_hw *hw,
 
 	src_rate = clk_hw_get_rate(req->best_parent_hw);
 
-	div = src_rate / req->rate;
+	div = DIV_ROUND_UP(src_rate, req->rate);
 
 	if (div >= 1 && div <= pre_div_max) {
 		req->best_parent_rate = src_rate;
@@ -728,7 +728,7 @@ static int clk_rcg_esc_set_rate(struct clk_hw *hw, unsigned long rate,
 		}
 	}
 
-	div = parent_rate / rate;
+	div = DIV_ROUND_UP(parent_rate, rate);
 
 	if (div >= 1 && div <= pre_div_max) {
 		f.pre_div = div;

-- 
2.52.1

