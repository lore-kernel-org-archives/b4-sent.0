From: Robert Ijtsma <robertijtsma@gmail.com>
Date: Mon, 07 Dec 2026 09:26:58 +0100
Subject: [PATCH] clk: qcom: dispcc-sm8250: use
 clk_rcg2_shared_no_init_park_ops for mdp_clk_src
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-clk-dispcc-sm8250-mdp-no-init-park-v1-1-fc8847e5dc3d@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXNQQrCMBBA0auUWTuQRJoGryIu4mTUsTYNmSpC6
 d2Nunyb/1dQrsIKh26Fyi9RmXOD3XVAt5ivjJKawRnnrTMD0mPEJFqIUKfgeoNTKphnlCwLllh
 HtCEOdu+p9zFAC5XKF3n/JsfT3/o835mWbxm27QNjJv6EhgAAAA==
X-Change-ID: 20261207-clk-dispcc-sm8250-mdp-no-init-park-18a7136c56a8
To: Bjorn Andersson <andersson@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, 
 Douglas Anderson <dianders@chromium.org>, 
 Jonathan Marek <jonathan@marek.ca>
Cc: Stephen Boyd <swboyd@chromium.org>, linux-arm-msm@vger.kernel.org, 
 Konrad Dybcio <konradybcio@kernel.org>, linux-clk@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Robert Ijtsma <robertijtsma@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796632018; l=1550;
 i=robertijtsma@gmail.com; s=20261122; h=from:subject:message-id;
 bh=u7WOPHqlR/GQcK5NMBCSvdSpDO4t1CLpd6yrj3UI0/I=;
 b=JfJDhSvnb1Kw2jW5rcYUrZBzPXnTwS0n6yznMI2lR24iLfxM/pZxn1njzFPoxmLFDBikSm5j/
 k+JtV6SF+dwBUqdrvgisM5lbnVcX6FIj8iCahe6iGn2e0+VwPSmAeRl
X-Developer-Key: i=robertijtsma@gmail.com; a=ed25519;
 pk=qiDyKVqFicxFIR5sB5m+p9SWPKL2/+mMoiQnUx0C9P0=
X-Endpoint-Received: by B4 Relay for robertijtsma@gmail.com/20261122 with auth_id=1604
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

disp_cc_mdss_mdp_clk_src is already configured and running when the
bootloader hands off an active splash framebuffer (such as the
2880x1920 UEFI display on SC8180X Microsoft Surface Pro X). Parking the
shared RCG to XO (19.2 MHz) at clock registration time causes an MDP
FIFO underrun and visible display glitch or blanking before the display
driver probes.

Switch disp_cc_mdss_mdp_clk_src to clk_rcg2_shared_no_init_park_ops so
its boot configuration is preserved at registration, matching
dispcc-sm8450 and dispcc-x1e80100.

Fixes: 01a0a6cc8cfd ("clk: qcom: Park shared RCGs upon registration")
Fixes: 80a18f4a8567 ("clk: qcom: Add display clock controller driver for SM8150 and SM8250")
Signed-off-by: Robert Ijtsma <robertijtsma@gmail.com>
---
 drivers/clk/qcom/dispcc-sm8250.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/clk/qcom/dispcc-sm8250.c b/drivers/clk/qcom/dispcc-sm8250.c
index dc62eb18deed..4a94b4c5a95d 100644
--- a/drivers/clk/qcom/dispcc-sm8250.c
+++ b/drivers/clk/qcom/dispcc-sm8250.c
@@ -564,7 +564,7 @@ static struct clk_rcg2 disp_cc_mdss_mdp_clk_src = {
 		.parent_data = disp_cc_parent_data_5,
 		.num_parents = ARRAY_SIZE(disp_cc_parent_data_5),
 		.flags = CLK_SET_RATE_PARENT,
-		.ops = &clk_rcg2_shared_ops,
+		.ops = &clk_rcg2_shared_no_init_park_ops,
 	},
 };
 

---
base-commit: 4843f6873f7c4835e62f2c73ba0fd538e57a2f22
change-id: 20261207-clk-dispcc-sm8250-mdp-no-init-park-18a7136c56a8

Best regards,
--  
Robert Ijtsma <robertijtsma@gmail.com>

