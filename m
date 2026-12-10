From: Mingjie Shen <shen497@purdue.edu>
Subject: [PATCH 0/2] clk: ti: Fix clkctrl clockdomain name fallback
Date: Thu, 10 Dec 2026 01:57:03 -0500
Message-Id: <20261210-clk-ti-clkctrl-clkdm-oob-v1-0-3f06e4b26fa0@purdue.edu>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAEFNGmsC/yWMQQqDMBAAvyJ7diGJJQG/Ih5i3Oq2aiRJiyD+3
 aQ9DXOYOSFSYIrQVicE+nJkv2WRdQVutttEyGN2UEJpqaRAt7wxcYFLYSkcV/R+QKubxhpr9EM
 YyPke6MnHb931f4+f4UUulR9c1w0wVoPKfAAAAA==
X-Change-ID: 20261210-clk-ti-clkctrl-clkdm-oob-a633a7a76407
To: Tero Kristo <kristo@kernel.org>, Stephen Boyd <sboyd@kernel.org>, 
 Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, Tony Lindgren <tony@atomide.com>
Cc: linux-omap@vger.kernel.org, linux-clk@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Mingjie Shen <shen497@purdue.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796885875; l=1235;
 i=shen497@purdue.edu; s=20261208; h=from:subject:message-id;
 bh=jtOUxIE/LBpstiMHUGz4f/0i55kX9sZKrpNI1rqXRGs=;
 b=FBomupqdtm+AE4spfY6xbyBkC+lRlbZREHLD20sQ1RhEu7sAQZqh/fW/FrM0/DiIAhhnIlF7e
 NRl3StblVBtB198OrxOXqfjegqHbGKENtK1atP0F3d8KrTbq9h2H51B
X-Developer-Key: i=shen497@purdue.edu; a=ed25519;
 pk=rs2rPQlpawFh2T+3EKQj3jd+QRFMHIBWwdxiQd1iiCA=
X-Endpoint-Received: by B4 Relay for shen497@purdue.edu/20261208 with auth_id=1790
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit 255584b13834 ("clk: ti: Stop using legacy clkctrl names for omap4
and 5") removed the only setter of TI_CLK_CLKCTRL_COMPAT. The DM814x and
DM816x clkctrl nodes named "clk" then began using a fallback that assumes
the node name ends in "clkctrl", leading to out-of-bounds writes.

The first patch checks the suffix before replacing it. With an existing
DM81xx DTB, the driver can register these clocks without a default
clockdomain. The second patch removes the unreachable compatibility
code.

Built the TI clock driver objects and affected board DTBs. Tested the
clockdomain name handling using a local KUnit suite on ARM QEMU with
KASAN enabled.

---
Mingjie Shen (2):
      clk: ti: clkctrl: Fix the out-of-bounds write in the default clkdm name
      clk: ti: Remove the unused TI_CLK_CLKCTRL_COMPAT legacy naming

 drivers/clk/ti/clk.c     | 15 +-----------
 drivers/clk/ti/clkctrl.c | 61 ++++++++++++++----------------------------------
 include/linux/clk/ti.h   |  1 -
 3 files changed, 19 insertions(+), 58 deletions(-)
---
base-commit: c3c3f8335c27dbba9bdd330ff30250380f67fac1
change-id: 20261210-clk-ti-clkctrl-clkdm-oob-a633a7a76407

Best regards,
--  
Mingjie Shen <shen497@purdue.edu>

