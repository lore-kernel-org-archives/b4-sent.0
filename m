From: Jens Glathe <jens.glathe@oldschoolsolutions.biz>
Date: Sun, 06 Dec 2026 21:50:42 +0100
Subject: [PATCH] clk: qcom: gcc-sc8280xp: Allow PCIe GDSCs to power off
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-sc8280xp_gdsc_allow_poff-v1-1-4ffa9a8a9e7d@oldschoolsolutions.biz>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/02OUWrDMBBEr2L2uwJrhdeyr1KCkXZXqcCJXCtNA
 yF3r6ih9PMNzMx7QtU9a4W5e8Ku91xzuTawbx3wR7ie1WRpDNgjWezJVPbo+8e2nKXyEta1fC9
 bSckQOUmRBufIQatvu6b8+J1+Px286+dXe7gdIcRQ1XC5XPJt7nCKGtEy2iBhxH6kCSMKTYkHL
 yx2kBBJJ/hv1mqH1/DnZTKzEcdlFRPDODr2TtGH+W7h9Hr9AHokPB/xAAAA
X-Change-ID: 20261206-sc8280xp_gdsc_allow_poff-663dfb653363
To: Bjorn Andersson <andersson@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>
Cc: linux-arm-msm@vger.kernel.org, linux-clk@vger.kernel.org, 
 Xilin Wu <sophon@radxa.com>, Johan Hovold <johan@kernel.org>, 
 Jens Glathe <jens.glathe@oldschoolsolutions.biz>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796590243; l=2449;
 i=jens.glathe@oldschoolsolutions.biz; s=20240919; h=from:subject:message-id;
 bh=pdPDbBRRnM1nwiB76bmkvSt4+GxJwg4OHKusD5jcUJw=;
 b=3V0IDID0R9UZ5iojQ2kw2Y8B7qHdeQeHJ1gPEArZbTs+s5zhXEJDw/2TLeeuQGWio43gw91wV
 O8hcNhz4vu0AlO/UWKyKYO6PiLR3KIpSzqwdqu1dQbb8tYm2VMKC0nD
X-Developer-Key: i=jens.glathe@oldschoolsolutions.biz; a=ed25519;
 pk=JcRJqJc/y8LsxOlPakALD3juGfOKmFBWtO+GfELMJVg=
X-Endpoint-Received: by B4 Relay for jens.glathe@oldschoolsolutions.biz/20240919 with auth_id=216
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The SC8280XP PCIe GDSCs were programmed as PWRSTS_RET_ON so they would
stay powered when the controller had no system-suspend support.
gdsc_disable() is a no-op for that state, so the domains remain on
across s2idle even after qcom_pcie_suspend_noirq() has torn the host
down.

The Qualcomm PCIe driver now shuts the host down in suspend_noirq and
reinitializes it on resume, as on X1E80100, whose PCIe GDSCs already
use PWRSTS_OFF_ON.  Switch the five SC8280XP PCIe GDSCs to
PWRSTS_OFF_ON so they can power off once the host has entered D3cold.

Tested on the Lenovo ThinkPad X13s: the PCIe GDSCs powered off during
s2idle (pm_genpd usage incremented, resume was clean).

Assisted-by: Grok Bot
Signed-off-by: Jens Glathe <jens.glathe@oldschoolsolutions.biz>
---
 drivers/clk/qcom/gcc-sc8280xp.c | 10 +++++-----
 1 file changed, 5 insertions(+), 5 deletions(-)

diff --git a/drivers/clk/qcom/gcc-sc8280xp.c b/drivers/clk/qcom/gcc-sc8280xp.c
index 2191e27626efb..b109f5b90627b 100644
--- a/drivers/clk/qcom/gcc-sc8280xp.c
+++ b/drivers/clk/qcom/gcc-sc8280xp.c
@@ -6781,7 +6781,7 @@ static struct gdsc pcie_2a_gdsc = {
 	.pd = {
 		.name = "pcie_2a_gdsc",
 	},
-	.pwrsts = PWRSTS_RET_ON,
+	.pwrsts = PWRSTS_OFF_ON,
 	.flags = VOTABLE | RETAIN_FF_ENABLE,
 };
 
@@ -6792,7 +6792,7 @@ static struct gdsc pcie_2b_gdsc = {
 	.pd = {
 		.name = "pcie_2b_gdsc",
 	},
-	.pwrsts = PWRSTS_RET_ON,
+	.pwrsts = PWRSTS_OFF_ON,
 	.flags = VOTABLE | RETAIN_FF_ENABLE,
 };
 
@@ -6803,7 +6803,7 @@ static struct gdsc pcie_3a_gdsc = {
 	.pd = {
 		.name = "pcie_3a_gdsc",
 	},
-	.pwrsts = PWRSTS_RET_ON,
+	.pwrsts = PWRSTS_OFF_ON,
 	.flags = VOTABLE | RETAIN_FF_ENABLE,
 };
 
@@ -6814,7 +6814,7 @@ static struct gdsc pcie_3b_gdsc = {
 	.pd = {
 		.name = "pcie_3b_gdsc",
 	},
-	.pwrsts = PWRSTS_RET_ON,
+	.pwrsts = PWRSTS_OFF_ON,
 	.flags = VOTABLE | RETAIN_FF_ENABLE,
 };
 
@@ -6825,7 +6825,7 @@ static struct gdsc pcie_4_gdsc = {
 	.pd = {
 		.name = "pcie_4_gdsc",
 	},
-	.pwrsts = PWRSTS_RET_ON,
+	.pwrsts = PWRSTS_OFF_ON,
 	.flags = VOTABLE | RETAIN_FF_ENABLE,
 };
 

---
base-commit: 29beb21c21ada7207692b2d69fc58dcd15dab6e9
change-id: 20261206-sc8280xp_gdsc_allow_poff-663dfb653363
prerequisite-change-id: 20261205-sc8280xp-icc-d3cold-ba773c83e28a:v1
prerequisite-patch-id: 0319c172dd128f75f12364aa1ad6b2f978313651

Best regards,
-- 
Jens Glathe <jens.glathe@oldschoolsolutions.biz>

