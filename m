From: Zhendong Liu <yzddmr6@gmail.com>
Date: Sat, 05 Dec 2026 18:56:43 +0800
Subject: [PATCH] clk: qcom: dispcc-sm8750: Stop disp_cc_mdss_mdp_clk_src
 from getting parked
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261205-upstream3-dispcc-sm8750-mdp-no-park-v1-1-0747375c5896@gmail.com>
X-B4-Tracking: v=1; b=H4sIAOrtE2sC/z2NwQ6CMBBEf4Xs2Y1QRRt/hXhot6tUbKldMCaEf
 xcw8fhmJm8mEM6eBS7FBJnfXnwfF6h2BVBr4p3Ru4VBlepUqbLGMcmQ2YQDOi+JCCXoc11icAl
 jj8nkDq3VR65crbUiWEwp881/tpfm+mMZ7YNpWNXrwhphtNlEatfof7Lfihf1AenZwTx/AZxh8
 NqxAAAA
X-Change-ID: 20261205-upstream3-dispcc-sm8750-mdp-no-park-bb84e1d5882c
To: Bjorn Andersson <andersson@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>
Cc: Junhao Xie <bigfoot@radxa.com>, Konrad Dybcio <konradybcio@kernel.org>, 
 Taniya Das <taniya.das@oss.qualcomm.com>, 
 Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>, 
 Krzysztof Kozlowski <krzk@kernel.org>, linux-arm-msm@vger.kernel.org, 
 linux-clk@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Zhendong Liu <yzddmr6@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796468203; l=3074;
 i=yzddmr6@gmail.com; s=20261028; h=from:subject:message-id;
 bh=+OsZiTc5oUDFfRmqgqXeYSwU8JD7RhQ++0OXdPWovx0=;
 b=ujbj0RBkL2knq7Z5yC2jPhzzhCNgWxutXpLH3r8m+njXXJi1gdHZYEo0zl62xmShsxJxZSvOY
 jgdUIL+6Q3dCLD2o068uji9D+TeOM2g0eCvl/f97FGRF8sxQ2ulQSad
X-Developer-Key: i=yzddmr6@gmail.com; a=ed25519;
 pk=QLT2mwairk4R38oU379hkHynqjoLrlqd0Cl1ERUqIqY=
X-Endpoint-Received: by B4 Relay for yzddmr6@gmail.com/20261028 with auth_id=1489
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Junhao Xie <bigfoot@radxa.com>

The bootloader on SM8750 devices can hand over with the display still
scanning out its splash screen, which simple-framebuffer or simpledrm
then keeps showing until the msm driver takes over. clk_rcg2_shared_ops
parks disp_cc_mdss_mdp_clk_src on XO when the clock is registered,
which drops the MDP core clock from 575 MHz (DISP_CC_PLL0) to 19.2 MHz
under the running scanout until a consumer enables the clock again.

On a Xiaomi Pad 8 Pro (dual-DSI DSC panel at 120 Hz), with a
simple-framebuffer node that holds the display clocks and power domains
and without clk_ignore_unused, the INTF1 and INTF2 underrun bits in the
MDP top-level interrupt status were already set at the first readout,
about 6 s after boot, in all six boots checked without this change. In
a boot with the RCG left alone at registration they stayed clear, the
timing engines kept counting at 120 Hz and the RCG kept its 575 MHz
configuration.

The other shared RCGs of this controller (mdss_ahb, mdss_esc0 and
mdss_esc1) already run from XO at handover on this device, so parking
them changes nothing, and they are left as they are.

Switch disp_cc_mdss_mdp_clk_src to clk_rcg2_shared_no_init_park_ops, as
already done for sc8280xp, x1e80100, sm8450, eliza, glymur and sm8250.

Fixes: f1080d8dab0f ("clk: qcom: dispcc-sm8750: Add SM8750 Display clock controller")
Signed-off-by: Junhao Xie <bigfoot@radxa.com>
[Zhendong: dropped the mdss_gdsc change, rewrote the commit message]
Signed-off-by: Zhendong Liu <yzddmr6@gmail.com>
---
This is the combined diff of commits 8dfa30816512 and 11463aa75c2e by
Junhao Xie in https://github.com/BigfootACA/linux (branch full-v7.1.3).
It has not been posted before, so I am sending it with his authorship
and his Signed-off-by from those commits; Junhao is on Cc.

The boots were on our downstream SM8750 tablet kernel with dispcc
built in. The register values are read from the MDP top-level
interrupt status (0x3C000300 without the change, 0x28000300 with it)
and the RCG CFG register (0x00100105, DISP_CC_PLL0 divided by 3, as
the bootloader set it). Built with W=1 (arm64 defconfig) on the base
commit below, no new warnings.

I used an AI coding assistant for this work. It ran the tests on the
tablet and drafted the commit message. I have reviewed both.
---
 drivers/clk/qcom/dispcc-sm8750.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/clk/qcom/dispcc-sm8750.c b/drivers/clk/qcom/dispcc-sm8750.c
index 3205ce5c1ad9..5e6151de8104 100644
--- a/drivers/clk/qcom/dispcc-sm8750.c
+++ b/drivers/clk/qcom/dispcc-sm8750.c
@@ -697,7 +697,7 @@ static struct clk_rcg2 disp_cc_mdss_mdp_clk_src = {
 		 * It is not clear whether such approach should be taken instead
 		 * of manual control.
 		 */
-		.ops = &clk_rcg2_shared_ops,
+		.ops = &clk_rcg2_shared_no_init_park_ops,
 	},
 };
 

---
base-commit: 4c2e4f42d53e425b90f07dc4c78e7b89aa2e0081
change-id: 20261205-upstream3-dispcc-sm8750-mdp-no-park-bb84e1d5882c

Best regards,
--  
Zhendong Liu <yzddmr6@gmail.com>

