From: Jian Hu <jian.hu@amlogic.com>
Subject: [PATCH 00/12] clk: Fix unchecked divider_get_val() errors
Date: Tue, 29 Dec 2026 19:44:24 +0800
Message-Id: <20261229-clk-divider-get-val-checks-v1-0-7a2384e5ab56@amlogic.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3MQQqDMBAF0KvIrB3QoWraq0gXkvwkg2JLUkJBv
 LvB5du8gzKSItOrOSihaNbPXtG3Ddm47AGsrpqkk7EXebLdVnZa1CFxwI/LsrGNsGtmP03GPCC
 D6TzV4Jvg9X/n8/s8L3eQ2lVsAAAA
X-Change-ID: 20261229-clk-divider-get-val-checks-f77884e2580f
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798544668; l=2412;
 i=jian.hu@amlogic.com; s=20261225; h=from:subject:message-id;
 bh=TXFVI3lDucqQCJLzygRNpFTjduk8ifh5CkFQh9Rt+5A=;
 b=rFbpd3c7uDvaty7tXxr5vf89Khr97im1vPU4Jc5BmUm8EZRh862qM5OXkSSsUr6Fj4ze0CrRF
 lDJzt0+SIhnBExwHk6pXxLkwtug8WNlHYxk+GKKBQYOXi8MPcGDmkLb
X-Developer-Key: i=jian.hu@amlogic.com; a=ed25519;
 pk=s0vLpX6fGNATP1IjsnrN0QwjwQX4WKz+dLjyhwULRvU=
X-Endpoint-Received: by B4 Relay for jian.hu@amlogic.com/20261225 with auth_id=1994
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

divider_get_val() returns -EINVAL when the requested rate cannot be
represented by the divider table or flags. Several clock drivers store
that return value in an unsigned variable and program it into the
divider register without checking for an error. An invalid rate then
corrupts the divider field instead of making set_rate() fail.

Fix the remaining unchecked callers in drivers/clk and in the MSM DSI
PHY driver by storing the divider_get_val() result in a signed
variable, returning the error before touching the register, and casting
the value to unsigned when shifting it into the register field.

The callers are split by driver so each fix can go through the
corresponding subsystem maintainer.

Signed-off-by: Jian Hu <jian.hu@amlogic.com>
---
Jian Hu (12):
      clk: actions: Handle divider_get_val() errors
      clk: versaclock3: Handle divider_get_val() errors
      clk: hisilicon: clkdivider-hi6220: Handle divider_get_val() errors
      clk: nuvoton: ma35d1-divider: Handle divider_get_val() errors
      clk: lpc32xx: Handle divider_get_val() errors
      clk: renesas: rzg2l: Handle divider_get_val() errors
      clk: sophgo: cv18xx-ip: Handle divider_get_val() errors
      clk: sophgo: sg2042-clkgen: Handle divider_get_val() errors
      clk: sophgo: sg2044: Handle divider_get_val() errors
      clk: sprd: Handle divider_get_val() errors
      clk: sunxi-ng: Handle divider_get_val() errors
      drm/msm/dsi: Handle divider_get_val() errors

 drivers/clk/actions/owl-divider.c          |  6 ++++--
 drivers/clk/clk-versaclock3.c              |  6 ++++--
 drivers/clk/hisilicon/clkdivider-hi6220.c  |  4 +++-
 drivers/clk/nuvoton/clk-ma35d1-divider.c   |  4 +++-
 drivers/clk/nxp/clk-lpc32xx.c              |  6 ++++--
 drivers/clk/renesas/rzg2l-cpg.c            |  4 +++-
 drivers/clk/sophgo/clk-cv18xx-ip.c         | 12 +++++++++---
 drivers/clk/sophgo/clk-sg2042-clkgen.c     |  7 +++++--
 drivers/clk/sophgo/clk-sg2044.c            |  4 +++-
 drivers/clk/sprd/div.c                     |  6 ++++--
 drivers/clk/sunxi-ng/ccu_div.c             |  6 ++++--
 drivers/gpu/drm/msm/dsi/phy/dsi_phy_14nm.c |  6 ++++--
 12 files changed, 50 insertions(+), 21 deletions(-)
---
base-commit: 65cf6d500df204cd5bb487773b26c9221d73a247
change-id: 20261229-clk-divider-get-val-checks-f77884e2580f

Best regards,
-- 
Jian Hu <jian.hu@amlogic.com>

