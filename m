From: Bin Kong <0x200kb@gmail.com>
Date: Mon, 07 Dec 2026 21:07:45 +0800
Subject: [PATCH] clk: qcom: mmcc-msm8960: Fix vfe_src MD and NS register
 offsets
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-lumia-01-mmcc-vfe-v1-1-ba3bb6118e03@gmail.com>
X-B4-Tracking: v=1; b=H4sIAKCvFmsC/yXMQQ6CMBBG4auQWTtJ2wUiVzEuyvRHx1A0LRASw
 t2tsPwW722UkRSZ2mqjhEWzfsYCe6lIXn58gjUUkzOuts5ceZijejaWYxThpQc3AdbcAsSHhkr
 3Teh1PZ73x+k8d2/I9B/Rvv8Al3vITnUAAAA=
X-Change-ID: 20261207-lumia-01-mmcc-vfe-8de109decad8
To: Jerome Brunet <jbrunet+clk@baylibre.com>, 
 Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Bjorn Andersson <andersson@kernel.org>
Cc: linux-clk@vger.kernel.org, Abel Vesa <abelvesa@kernel.org>, 
 linux-arm-msm@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796648869; l=1779;
 i=0x200kb@gmail.com; s=lumia-b4; h=from:subject:message-id;
 bh=aI5GzLUzJz2gOWncUR9UpfzYFpJfiJPTuFlr1+Ol788=;
 b=doiEJm0tjHBRDftJ6SBoDGRr4tziyLMzWI1xs+zPaRx7Hc8SNhxcx0UYYmv3wHPBKSUpFYwxJ
 GfAkMjbppFpBLCgd5j3qqytdSJps+w9ql6p+8v0/eUMyHHkFetZAKCd
X-Developer-Key: i=0x200kb@gmail.com; a=ed25519;
 pk=JxrXstI7t0Ch0PtgQy9T7B6frkqCxfLPD8H4RK9kxxU=
X-Endpoint-Received: by B4 Relay for 0x200kb@gmail.com/lumia-b4 with auth_id=1779
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

vfe_src declares an M/N counter (.mn) but omits .md_reg and sets .ns_reg
to 0x0108. On MSM8960 MMCC, VFE_MD is located at offset 0x0108 and VFE_NS
at offset 0x010c, so rate updates overwrite VFE_MD with NS fields and
leave VFE_NS unprogrammed.

Set .ns_reg to 0x010c and .md_reg to 0x0108.

Tested on Nokia Lumia 1020 (MSM8960) while bringing up VFE33 camera
capture; before this change vfe_src rate updates failed to program VFE_NS.

Fixes: 6d00b56fe8c6 ("clk: qcom: Add support for MSM8960's multimedia clock controller (MMCC)")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Kong <0x200kb@gmail.com>
---
Base: linux-next (next-20261204)

Note on sibling check: audited all clk_rcg definitions with .mn in
drivers/clk/qcom/mmcc-msm8960.c and drivers/clk/qcom/gcc-msm8960.c;
vfe_src is the only entry missing .md_reg.

Tool disclosure: an AI coding assistant assisted with auditing the clock
tables and drafting this patch; the fix was verified on real MSM8960
hardware (Nokia Lumia 1020 RM-875) running Linux 6.12 and rebased onto
linux-next (next-20261204).
---
 drivers/clk/qcom/mmcc-msm8960.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/drivers/clk/qcom/mmcc-msm8960.c b/drivers/clk/qcom/mmcc-msm8960.c
index a67df8335..33dedd291 100644
--- a/drivers/clk/qcom/mmcc-msm8960.c
+++ b/drivers/clk/qcom/mmcc-msm8960.c
@@ -1786,7 +1786,8 @@ static const struct freq_tbl clk_tbl_vfe[] = {
 };
 
 static struct clk_rcg vfe_src = {
-	.ns_reg = 0x0108,
+	.ns_reg = 0x010c,
+	.md_reg = 0x0108,
 	.mn = {
 		.mnctr_en_bit = 5,
 		.mnctr_reset_bit = 7,

---
base-commit: 29beb21c21ada7207692b2d69fc58dcd15dab6e9
change-id: 20261207-lumia-01-mmcc-vfe-8de109decad8

Best regards,
--  
Bin Kong <0x200kb@gmail.com>

