From: Yong Zhang <zy349931@163.com>
Subject: [PATCH v3 0/2] clk: qcom: dispcc-sm8550: fix the MDP RCG parking
 regression
Date: Mon, 14 Dec 2026 18:03:49 +0800
Message-Id: <20261214-b4-rcg-v3-v3-0-0266a86b4df6@163.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/x3MyQmAMBAF0FaGf3bALG5pRTy4jDoXlQREkPQu+
 Ap4L5JElYRAL6LcmvQ8EMgVhHkfj01YFwSCLW1trPE8eY7zxrdj572RqunarnIoCFeUVZ//6oe
 cP4hS6EdbAAAA
X-Change-ID: 20261214-b4-rcg-v3-3441e5798953
To: sboyd@kernel.org, andersson@kernel.org
Cc: linux-clk@vger.kernel.org, Yong Zhang <zy349931@163.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797242631; l=1363;
 i=zy349931@163.com; s=20261214; h=from:subject:message-id;
 bh=xBW1kw8snyL4590HCccXPoxCSIKrg5/Y/QE1Sdwhdqk=;
 b=vsgWxoqXJjDbwtOGAzRLEI0FWvwtNPu6PS9tYvNYuJHucLQ+U2GRuFMYLz5i248uZxki+ALCl
 e2zI/8om1vWD76UzhjAIVtUPhLlDxdqzqTzGm8FBdBV+/t/Wx+m/HGu
X-Developer-Key: i=zy349931@163.com; a=ed25519;
 pk=hK76ZUNMQCDoS1asHLzFDYD4z4nK3TOXKcb30dSPTVI=
X-Endpoint-Received: by B4 Relay for zy349931@163.com/20261214 with auth_id=1867
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The applied dispcc-sm8550 change switched disp_cc_mdss_mdp_clk_src to
clk_rcg2_shared_no_init_park_ops to silence the init-time "RCG did not
turn on" message.  That leaves the RCG running from disp_cc_pll0 while
the clock is not marked enabled; if the display driver probes after
late_initcall_sync, clk_disable_unused_subtree() can disable and reset
the PLL, and powering on mdss_gdsc later wedges the GDSC.

Revert that change to restore the safe parking behavior, and quiet the
expected init-time force-enable timeout in clk-rcg2 so the boot log
stays clean without leaving the RCG unparked.

v1 (db2fdc637d82) is already in the Qualcomm clock tree; v2 was a
duplicate of v1 and was withdrawn in the thread, so this is the actual
follow-up.

Changes in v3:
- Fix the regression reported for v1/v2: park the RCG again and only
  quiet the init-time timeout.

---
Yong Zhang (2):
      Revert "clk: qcom: dispcc-sm8550: do not park the MDP RCG at probe"
      clk: qcom: clk-rcg2: quiet the init-time force-enable timeout

 drivers/clk/qcom/clk-rcg2.c      | 22 +++++++++++++++-------
 drivers/clk/qcom/dispcc-sm8550.c |  2 +-
 2 files changed, 16 insertions(+), 8 deletions(-)
---
base-commit: ae50c181b7c7be8ba8a83ff67ac00ecb749f658f
change-id: 20261214-b4-rcg-v3-3441e5798953

Best regards,
-- 
Yong Zhang <zy349931@163.com>

