From: Zhongyuan Zhang <zhongyuan026@gmail.com>
Date: Tue, 08 Dec 2026 18:41:53 +0100
Subject: [PATCH] clk: qcom: gcc-sm8550: Do not turn off USB GDSCs during
 gdsc_disable()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-upstream-sm8550-usb-gdsc-v1-1-2c458c26e366@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMQQ7CIBBFr9LM2okUxaBXMS4GOraYgA0DpknTu
 0t1+X7+eysI58ACt26FzJ8g4Z0a9IcO/ERpZAxDY9BKX3qtLNZZSmaKKNEao7CKw3EQj44Nnfm
 kydkrNH3O/AzLL31//Fmqe7Eve29/OBJGlyn5aZ8SL+UYSQpn2LYvscz2WZoAAAA=
X-Change-ID: 20261208-upstream-sm8550-usb-gdsc-be5a4e32ab89
To: Bjorn Andersson <andersson@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, 
 Konrad Dybcio <konradybcio@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, linux-clk@vger.kernel.org, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Krishna Kurapati <krishna.kurapati@oss.qualcomm.com>, 
 Zhongyuan Zhang <zhongyuan026@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796751734; l=3121;
 i=zhongyuan026@gmail.com; s=20261204; h=from:subject:message-id;
 bh=a6ERyL2HTIjaCBP/k71/UDYIJJUF4dsjcBKxpihXdbk=;
 b=wrWZ0kcltdaDoMKZn74nMwmj4w9OQI/z4GiMLbfEBk05AiRe0tSUlM+2XPARXm1kFmIAKnmTI
 UAmfmGOSCRNCk6kMSP9MShCaXjoBFdDI8bhMeS2zQxm0/kmRjczzmVO
X-Developer-Key: i=zhongyuan026@gmail.com; a=ed25519;
 pk=LXUzJruFhHk72kGUipnMzWjZmowP81WocjfgTfEt5CU=
X-Endpoint-Received: by B4 Relay for zhongyuan026@gmail.com/20261204 with auth_id=1741
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

With PWRSTS_OFF_ON, the USB controller and USB3 PHY power domains are
switched off during system suspend when USB wakeup is not enabled. The
controller comes back with its flops retained (RETAIN_FF_ENABLE) but its
memories cleared: on resume in host mode it issues a DMA write to an
unmapped address (arm-smmu context fault on the USB controller's stream
ID), xHCI reports a Host System Error, and every device behind the root
port is lost until the cable is plugged in again.

Keep both domains in retention, as commit 8b75c2973997 ("clk: qcom:
gcc-sm8650: Do not turn off USB GDSCs during gdsc_disable()") did for
SM8650 and as SC8280XP and X1E80100 already do.

Tested on the Xiaomi 13 Ultra (SM8550; v7.4-rc5 with out-of-tree board
support, gcc-sm8550.c is unchanged in linux-next) with a USB hub behind
a USB-C DisplayPort monitor: without this change the hub and its devices
are gone after a 15 s s2idle suspend; with it they stay enumerated.

Fixes: 955f2ea3b9e9 ("clk: qcom: Add GCC driver for SM8550")
Assisted-by: Claude:claude-opus-5-5
Signed-off-by: Zhongyuan Zhang <zhongyuan026@gmail.com>
---
Same change as the SM8650 one referenced in the commit message. Neil
suggested switching SM8550 as well in the SM8450 thread:
https://lore.kernel.org/r/c3c3826b-ed90-42b1-998c-7b482b0cb051@linaro.org

Bjorn asked in that thread for a documented reason why retention is
needed:
https://lore.kernel.org/r/ufhknluapvb24r7p6sykxmj34gtjp6s4mejitj7d67uf6hobdq@4braukg5loxr
What I see on SM8550 is the host mode case discussed there: USB wakeup
is not enabled, so the domain collapses at system suspend while devices
are attached. On resume the controller DMA-writes to an unmapped address
(SMMU context fault on its stream ID), xHCI reports a Host System Error
and every device is lost. With retention they stay enumerated. I have
not measured the power cost of retention against off. Limiting retention
to host mode from dwc3-qcom, as suggested there, would also cover this
case; until then this matches SM8650, SC8280XP and X1E80100.

Only tested on SM8550 (Xiaomi 13 Ultra); SM8450 also still uses
PWRSTS_OFF_ON for these domains but I have no hardware to test it.
---
 drivers/clk/qcom/gcc-sm8550.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/drivers/clk/qcom/gcc-sm8550.c b/drivers/clk/qcom/gcc-sm8550.c
index 80a44ff7d211..ec903f1d13a9 100644
--- a/drivers/clk/qcom/gcc-sm8550.c
+++ b/drivers/clk/qcom/gcc-sm8550.c
@@ -3063,7 +3063,7 @@ static struct gdsc usb30_prim_gdsc = {
 	.pd = {
 		.name = "usb30_prim_gdsc",
 	},
-	.pwrsts = PWRSTS_OFF_ON,
+	.pwrsts = PWRSTS_RET_ON,
 	.flags = POLL_CFG_GDSCR | RETAIN_FF_ENABLE,
 };
 
@@ -3072,7 +3072,7 @@ static struct gdsc usb3_phy_gdsc = {
 	.pd = {
 		.name = "usb3_phy_gdsc",
 	},
-	.pwrsts = PWRSTS_OFF_ON,
+	.pwrsts = PWRSTS_RET_ON,
 	.flags = POLL_CFG_GDSCR | RETAIN_FF_ENABLE,
 };
 

---
base-commit: 065bc586f60ad077f3887e9d1ebf3b8b9600aecf
change-id: 20261208-upstream-sm8550-usb-gdsc-be5a4e32ab89

Best regards,
--  
Zhongyuan Zhang <zhongyuan026@gmail.com>

