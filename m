From: Jian Hu <jian.hu@amlogic.com>
Date: Tue, 29 Dec 2026 19:44:35 +0800
Subject: [PATCH 11/12] clk: sunxi-ng: Handle divider_get_val() errors
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-clk-divider-get-val-checks-v1-11-7a2384e5ab56@amlogic.com>
References: <20261229-clk-divider-get-val-checks-v1-0-7a2384e5ab56@amlogic.com>
In-Reply-To: <20261229-clk-divider-get-val-checks-v1-0-7a2384e5ab56@amlogic.com>
To: Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, 
 =?utf-8?q?Andreas_F=C3=A4rber?= <afaerber@suse.de>, 
 Manivannan Sadhasivam <mani@kernel.org>, 
 Biju Das <biju.das.jz@bp.renesas.com>, 
 Zhangfei Gao <zhangfei.gao@linaro.org>, 
 Haojian Zhuang <haojian.zhuang@linaro.org>, 
 Jorge Ramirez-Ortiz <jorge.ramirez@oss.qualcomm.com>, 
 Bintian Wang <bintian.wang@huawei.com>, 
 Michael Turquette <mturquette@linaro.org>, 
 Jacky Huang <ychuang3@nuvoton.com>, Shan-Chun Hung <schung@nuvoton.com>, 
 Krzysztof Kozlowski <krzk@kernel.org>, Arnd Bergmann <arnd@arndb.de>, 
 Vladimir Zapolskiy <vz@mleia.com>, 
 Piotr Wojtaszczyk <piotr.wojtaszczyk@timesys.com>, 
 Michael Turquette <mturquette@baylibre.com>, 
 Geert Uytterhoeven <geert+renesas@glider.be>, 
 Claudiu Beznea <claudiu.beznea.uj@bp.renesas.com>, 
 Chen Wang <chen.wang@linux.dev>, Inochi Amaoto <inochiama@gmail.com>, 
 Orson Zhai <orsonzhai@gmail.com>, 
 Baolin Wang <baolin.wang@linux.alibaba.com>, 
 Chunyan Zhang <zhang.lyra@gmail.com>, Chen-Yu Tsai <wens@kernel.org>, 
 Jernej Skrabec <jernej.skrabec@gmail.com>, 
 Samuel Holland <samuel@sholland.org>, Maxime Ripard <mripard@kernel.org>, 
 Rob Clark <robin.clark@oss.qualcomm.com>, 
 Dmitry Baryshkov <lumag@kernel.org>, 
 Abhinav Kumar <abhinav.kumar@linux.dev>, 
 Jessica Zhang <jesszhan0024@gmail.com>, Sean Paul <sean@poorly.run>, 
 Marijn Suijten <marijn.suijten@somainline.org>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Archit Taneja <architt@codeaurora.org>
Cc: linux-clk@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-actions@lists.infradead.org, linux-kernel@vger.kernel.org, 
 linux-renesas-soc@vger.kernel.org, Inochi Amaoto <inochiama@outlook.com>, 
 sophgo@lists.linux.dev, Chen Wang <unicorn_wang@outlook.com>, 
 Stephen Boyd <sboyd@codeaurora.org>, linux-sunxi@lists.linux.dev, 
 linux-arm-msm@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 freedreno@lists.freedesktop.org, Jian Hu <jian.hu@amlogic.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798544668; l=1720;
 i=jian.hu@amlogic.com; s=20261225; h=from:subject:message-id;
 bh=QLwS+lojQPR2Yz8nCusfSg+1O3138iYCgMX65WHMAGA=;
 b=r9I3PxRmuAhNAetzTLIxHx/XljleSYh2ZeGbQEoEudHLzk7HyojD+zACFN0PV+P/QZJVJ/JVo
 qMdA5wTSW11CyB6b/mSgh2m5cHHNwfiiJ2+utFLIJu9UoR531TvPvG6
X-Developer-Key: i=jian.hu@amlogic.com; a=ed25519;
 pk=s0vLpX6fGNATP1IjsnrN0QwjwQX4WKz+dLjyhwULRvU=
X-Endpoint-Received: by B4 Relay for jian.hu@amlogic.com/20261225 with auth_id=1994
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

divider_get_val() returns -EINVAL when the requested rate cannot be
represented by the divider table or flags. ccu_div_set_rate() stores the
result in an unsigned long and writes it shifted into the register
without checking for an error, so an invalid rate corrupts the divider
field instead of failing.

Store the result in an int and return the error before updating the
register.

Fixes: e9b93213103f ("clk: sunxi-ng: Add divider")
Signed-off-by: Jian Hu <jian.hu@amlogic.com>
---
 drivers/clk/sunxi-ng/ccu_div.c | 6 ++++--
 1 file changed, 4 insertions(+), 2 deletions(-)

diff --git a/drivers/clk/sunxi-ng/ccu_div.c b/drivers/clk/sunxi-ng/ccu_div.c
index c385e0160f13..c27be7be8168 100644
--- a/drivers/clk/sunxi-ng/ccu_div.c
+++ b/drivers/clk/sunxi-ng/ccu_div.c
@@ -103,7 +103,7 @@ static int ccu_div_set_rate(struct clk_hw *hw, unsigned long rate,
 {
 	struct ccu_div *cd = hw_to_ccu_div(hw);
 	unsigned long flags;
-	unsigned long val;
+	int val;
 	u32 reg;
 
 	parent_rate = ccu_mux_helper_apply_prediv(&cd->common, &cd->mux, -1,
@@ -114,6 +114,8 @@ static int ccu_div_set_rate(struct clk_hw *hw, unsigned long rate,
 
 	val = divider_get_val(rate, parent_rate, cd->div.table, cd->div.width,
 			      cd->div.flags);
+	if (val < 0)
+		return val;
 
 	spin_lock_irqsave(cd->common.lock, flags);
 
@@ -122,7 +124,7 @@ static int ccu_div_set_rate(struct clk_hw *hw, unsigned long rate,
 	if (cd->common.features & CCU_FEATURE_UPDATE_BIT)
 		reg |= CCU_SUNXI_UPDATE_BIT;
 
-	writel(reg | (val << cd->div.shift),
+	writel(reg | ((u32)val << cd->div.shift),
 	       cd->common.base + cd->common.reg);
 
 	spin_unlock_irqrestore(cd->common.lock, flags);

-- 
2.53.0

