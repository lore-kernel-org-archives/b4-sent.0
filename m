From: Alexandre Hamamdjian <azkali.limited@gmail.com>
Date: Fri, 25 Dec 2026 14:14:57 +0700
Subject: [PATCH] clk: tegra114: Do not pre-initialize display clocks parent
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-tegra114-disp-clk-init-v1-1-4b676e0531b1@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMTQ6CQAxA4auQrm3CFCHCVYyL+SlYJQOZjsSEc
 HdHXX6L93ZQTsIKQ7VD4k1UllhgThX4u40To4RioJo6Q9Ri5ilZY84YRFf08xMlSsaeA11c1zj
 rWyjxmniU9298vf2tL/dgn783OI4PbWWGBHoAAAA=
X-Change-ID: 20261225-tegra114-disp-clk-init-9ed28b63bac5
To: Prashant Gaikwad <pgaikwad@nvidia.com>, Stephen Boyd <sboyd@kernel.org>, 
 Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, 
 Thierry Reding <thierry.reding@kernel.org>, 
 Jonathan Hunter <jonathanh@nvidia.com>
Cc: Svyatoslav Ryhel <clamor95@gmail.com>, linux-clk@vger.kernel.org, 
 linux-tegra@vger.kernel.org, 
 Alexandre Hamamdjian <azkali.limited@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798182896; l=2240;
 i=azkali.limited@gmail.com; s=20260510; h=from:subject:message-id;
 bh=QizQtH/QGBv6QS9bV8XDTrg1xgTAUEXINCsaF7vibZE=;
 b=Spfl/aPhJN467SGaOo0DFio5vIJ5niOnzz2LxlAj1OUFzJpV84OnUWPTVOHvxKYQJSjFdUkNZ
 ZTPTPo2nBKlDdY4GTNVCK4whboJ7d39w84m0MB+exg+vWiMcMcakaCq
X-Developer-Key: i=azkali.limited@gmail.com; a=ed25519;
 pk=I0Z0IdCdQJqNGX+FQUnXhrHg950u3cM6Xzz3YT6JOyQ=
X-Endpoint-Received: by B4 Relay for azkali.limited@gmail.com/20260510 with auth_id=774
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

init_table[] in clk-tegra114.c still reparents TEGRA114_CLK_DISP1 and
TEGRA114_CLK_DISP2 to TEGRA114_CLK_PLL_P at arch_initcall.

Because tegra_clk_disp1 has no CLK_SET_PARENT_GATE, clk_set_parent()
immediately switches CLK_SOURCE_DISP1 away from PLL_D_OUT0 while the
bootloader display is scanning out, desynchronizing the pixel clock from
the DSI bit clock when simple-framebuffer/simpledrm is used.

As in commit cb98598e68aa ("clk: tegra20/30: Don't pre-initialize
displays parent clock"), pre-setting the parent is unnecessary because
tegra-drm explicitly selects the proper parent in tegra_dc_commit_state().
Tegra20, Tegra30, Tegra124, and Tegra210 already omit DISP1/DISP2 from
init_table[].

This is a complementary fix for the simple-framebuffer node in the LG
LH500WX1-SD03 panel series (v3). Tested on an NVIDIA SHIELD Portable
(tegra114-roth) with simpledrm and tegra-drm across boot and DPMS cycles.

Signed-off-by: Alexandre Hamamdjian <azkali.limited@gmail.com>
---
I reviewed and tested this change on the NVIDIA SHIELD Portable.
An AI assistant helped identify the init_table[] reparenting, drafted
this commit message, and ran the builds and on-device tests.
---
 drivers/clk/tegra/clk-tegra114.c | 2 --
 1 file changed, 2 deletions(-)

diff --git a/drivers/clk/tegra/clk-tegra114.c b/drivers/clk/tegra/clk-tegra114.c
index 392eacf91e35..bace0c657eac 100644
--- a/drivers/clk/tegra/clk-tegra114.c
+++ b/drivers/clk/tegra/clk-tegra114.c
@@ -1151,8 +1151,6 @@ static struct tegra_clk_init_table init_table[] __initdata = {
 	{ TEGRA114_CLK_HOST1X, TEGRA114_CLK_PLL_P, 136000000, 0 },
 	{ TEGRA114_CLK_DFLL_SOC, TEGRA114_CLK_PLL_P, 51000000, 1 },
 	{ TEGRA114_CLK_DFLL_REF, TEGRA114_CLK_PLL_P, 51000000, 1 },
-	{ TEGRA114_CLK_DISP1, TEGRA114_CLK_PLL_P, 0, 0 },
-	{ TEGRA114_CLK_DISP2, TEGRA114_CLK_PLL_P, 0, 0 },
 	{ TEGRA114_CLK_GR2D, TEGRA114_CLK_PLL_C2, 300000000, 0 },
 	{ TEGRA114_CLK_GR3D, TEGRA114_CLK_PLL_C2, 300000000, 0 },
 	{ TEGRA114_CLK_DSIALP, TEGRA114_CLK_PLL_P, 68000000, 0 },

---
base-commit: 4ec6bc80cce1534fe02ad10f031a47952b7affa7
change-id: 20261225-tegra114-disp-clk-init-9ed28b63bac5

Best regards,
--  
Alexandre Hamamdjian <azkali.limited@gmail.com>

