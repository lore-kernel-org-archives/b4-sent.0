From: Rajan Yadav <rajanyadav0307@gmail.com>
Subject: [PATCH v2 0/2] usb: musb: sunxi: Fix unbinding and rebinding
Date: Mon, 14 Dec 2026 10:47:06 -0600
Message-Id: <20261214-musb-sunxi-unbind-v2-0-a763be8ed68b@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAIodIGsC/32Nyw6CMBBFf4XM2jFtU5G48j8Mi76AMVJMhxIM4
 d8F3Ls8ybnnLsAhUWC4FQukMBHTEDdQpwJcZ2IbkPzGoIQqpZQC+8wWOceZMEdL0aMyVnvhS+u
 uJWy7dwoNzUfzUf+Ys30GN+6h3eiIxyF9jtNJ7t6//iRRoK+UvFS6cdroe9sbep3d0EO9rusXX
 nJcV8QAAAA=
X-Change-ID: 20261110-musb-sunxi-unbind-2ab4d0d6bc76
To: Bin Liu <b-liu@ti.com>, Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Chen-Yu Tsai <wens@kernel.org>, Jernej Skrabec <jernej.skrabec@gmail.com>, 
 Samuel Holland <samuel@sholland.org>
Cc: regressions@lists.linux.dev, Zijun Hu <zijun.hu@oss.qualcomm.com>, 
 Chanwoo Choi <cw00.choi@samsung.com>, Maxime Ripard <mripard@kernel.org>, 
 linux-usb@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-sunxi@lists.linux.dev, linux-kernel@vger.kernel.org, 
 Rajan Yadav <rajanyadav0307@gmail.com>, stable@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797266827; l=1562;
 i=rajanyadav0307@gmail.com; s=20261103; h=from:subject:message-id;
 bh=sXCbEeIQr6xdiuH5Z572vJzvcvU0xNsdF5PNAaFrJoI=;
 b=KLqJk69/skPc0D9y5WTlnmaWW33L9yIw3uILLwUTIiWm0YFpZCm+/FC3ut7Q4Eg2SMyxCgAYN
 yAxATcWOuCBA9vBhpBfJQtLB0vAaK5KpevNz/YcwviRa7ZK/CsQ5OFX
X-Developer-Key: i=rajanyadav0307@gmail.com; a=ed25519;
 pk=4ZPeiP5qrv2b44q/Obxi2koUS70Q6npbttJnpUoTlgg=
X-Endpoint-Received: by B4 Relay for rajanyadav0307@gmail.com/20261103 with auth_id=1391
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series fixes two bugs in the sunxi musb glue:

1. Unbinding the glue gives a use-after-free in devm_usb_phy_release(),
   a regression since v6.12 (commit 498dbd9aea20). Patch 1 fixes it the
   same way as the mediatek fix, commit 9e849380e3f8 in usb-next.

2. Binding the musb-hdrc child again fails with -EEXIST, because the
   extcon notifier is not unregistered when the child unbinds. Patch 2
   fixes it.

Tested on a KickPi K5C (Allwinner A133) with v7.4-rc1 and KASAN.
Patch 2 was only tested on top of patch 1.

Signed-off-by: Rajan Yadav <rajanyadav0307@gmail.com>
---
Changes in v2:
- Patch 2: also cancel glue->work on the init error path (Sashiko).
- Rewrote the commit messages; moved the AI notes below the ---.
- Dropped the mediatek.c note; commit 9e849380e3f8 fixed it.
- Link to v1: https://patch.msgid.link/20261110-musb-sunxi-unbind-v1-0-d821584fc4a4@gmail.com

I used Claude Code (Anthropic, Opus 5.5) on this series.
It found the causes, wrote the fixes and the tests.
I reviewed the code and ran the tests on my K5C.

---
Rajan Yadav (2):
      usb: musb: sunxi: Unregister the generic PHY after dropping its reference
      usb: musb: sunxi: Unregister the extcon notifier in sunxi_musb_exit()

 drivers/usb/musb/sunxi.c | 47 +++++++++++++++++++++++++++++++++++------------
 1 file changed, 35 insertions(+), 12 deletions(-)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261110-musb-sunxi-unbind-2ab4d0d6bc76

Best regards,
--  
Rajan Yadav <rajanyadav0307@gmail.com>

