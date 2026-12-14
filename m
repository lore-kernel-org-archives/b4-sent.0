From: Yong Zhang <zy349931@163.com>
Subject: [PATCH v4 0/2] clk: qcom: dispcc-sm8550: fix the MDP RCG parking
 regression
Date: Mon, 14 Dec 2026 18:16:23 +0800
Message-Id: <20261214-b4-rcg-v4-v4-0-6cb064cb7c16@163.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/x3MwQmAMAwF0FXCPxvQWCx2FfGgbdRcVFoQQdxd8
 A3wHhTNpgWBHmS9rNixI5CrCHGb9lXZEgJBaukaaRzPjnNc+XLsk3jf+q6WPqIinFkXu/9rGN/
 3A6GIzotbAAAA
X-Change-ID: 20261214-b4-rcg-v4-7d277376029c
To: sboyd@kernel.org, andersson@kernel.org
Cc: jbrunet+clk@baylibre.com, linux-clk@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, abelvesa@kernel.org, bmasney+clk@redhat.com, 
 Yong Zhang <zy349931@163.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797243386; l=1452;
 i=zy349931@163.com; s=20261214; h=from:subject:message-id;
 bh=mBYRwf/88vzumX7/jn00LrNpwZZ6B0Xrbfriihay6R8=;
 b=nh5Ir1xuQsOBn0oTRd10qVv8mTIeSwbQIDjiOzdhT4Ofs/uOJtXGGqsLs4sRJPsFuBmy4Ne2X
 Dd/xnd9OC+0C9aZYfUyiLLJJnq1gxkOrqq/O6A69/ZiboZeK6aqk+yD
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

This series is based on the Qualcomm clock tree at db2fdc637d82, where
the no_init_park change is applied.

Changes in v4:
- Rebase onto db2fdc637d82 so the revert has the correct base.
- No code changes since v3.

v3 did not apply to mainline because it is a follow-up to a commit in
the Qualcomm clock tree; this version states the base explicitly.

---
Yong Zhang (2):
      Revert "clk: qcom: dispcc-sm8550: do not park the MDP RCG at probe"
      clk: qcom: clk-rcg2: quiet the init-time force-enable timeout

 drivers/clk/qcom/clk-rcg2.c      | 22 +++++++++++++++-------
 drivers/clk/qcom/dispcc-sm8550.c |  2 +-
 2 files changed, 16 insertions(+), 8 deletions(-)
---
base-commit: db2fdc637d820c3fcd161c1b899aecdf2d8cf218
change-id: 20261214-b4-rcg-v4-7d277376029c

Best regards,
-- 
Yong Zhang <zy349931@163.com>

