From: Jian Hu <jian.hu@amlogic.com>
Date: Tue, 29 Dec 2026 19:44:34 +0800
Subject: [PATCH 10/12] clk: sprd: Handle divider_get_val() errors
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-clk-divider-get-val-checks-v1-10-7a2384e5ab56@amlogic.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798544668; l=1404;
 i=jian.hu@amlogic.com; s=20261225; h=from:subject:message-id;
 bh=cM4L2jaLdJ0ed+jYj550A72wgX60j82caZCuj6dvMb0=;
 b=75lIq7/OzciRny+NXz3JwKqafXNgcDYzl0tvMFfF8lM7FPcdAzMw+ieKAdJCtqzLai9ww76rM
 jKJBdCMjV1+BXD1jPfIWFQDyeglIQg04TCUvl/1CMu7ASBm+WvjJ0Xs
X-Developer-Key: i=jian.hu@amlogic.com; a=ed25519;
 pk=s0vLpX6fGNATP1IjsnrN0QwjwQX4WKz+dLjyhwULRvU=
X-Endpoint-Received: by B4 Relay for jian.hu@amlogic.com/20261225 with auth_id=1994
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

divider_get_val() returns -EINVAL when the requested rate cannot be
represented by the divider table or flags. sprd_div_helper_set_rate()
stores the result in an unsigned long and writes it shifted into the
divider register without checking for an error, so an invalid rate
corrupts the register instead of failing.

Store the result in an int and return the error before updating the
register.

Fixes: e3f05d3b18e6 ("clk: sprd: add divider clock support")
Signed-off-by: Jian Hu <jian.hu@amlogic.com>
---
 drivers/clk/sprd/div.c | 6 ++++--
 1 file changed, 4 insertions(+), 2 deletions(-)

diff --git a/drivers/clk/sprd/div.c b/drivers/clk/sprd/div.c
index cd57163a7204..a00a3dfce76d 100644
--- a/drivers/clk/sprd/div.c
+++ b/drivers/clk/sprd/div.c
@@ -46,17 +46,19 @@ int sprd_div_helper_set_rate(const struct sprd_clk_common *common,
 			     unsigned long rate,
 			     unsigned long parent_rate)
 {
-	unsigned long val;
+	int val;
 	unsigned int reg;
 
 	val = divider_get_val(rate, parent_rate, NULL,
 			      div->width, 0);
+	if (val < 0)
+		return val;
 
 	regmap_read(common->regmap, common->reg + div->offset, &reg);
 	reg &= ~GENMASK(div->width + div->shift - 1, div->shift);
 
 	regmap_write(common->regmap, common->reg + div->offset,
-			  reg | (val << div->shift));
+			  reg | ((unsigned int)val << div->shift));
 
 	return 0;
 

-- 
2.53.0

