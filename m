From: Rajan Yadav <rajanyadav0307@gmail.com>
Subject: [PATCH v3 0/3] usb: musb: sunxi: Fix unbinding and rebinding
Date: Tue, 15 Dec 2026 00:57:51 -0600
Message-Id: <20261215-musb-sunxi-unbind-v3-0-b3c338e97f5f@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAO/kIGsC/33NTQ7CIBCG4asY1mKAIm1ceQ/jgr+2Yyw1UEhN0
 7sLdaEL4/JNvnlmQcF6sAGddgvyNkGA0eWo9juke+k6i8HkRowwQSkleIhB4RDdDDg6Bc5gJhU
 3xAila4Hy3cPbFubNvFzfHaK6WT0VqCx6CNPon9vTRMvun58oJtg0jB4b3mou+bkbJNwPehxQ8
 RP7CIzyXwLLgqxFpWxjjWjUt7Cu6wub19edBgEAAA==
X-Change-ID: 20261110-musb-sunxi-unbind-2ab4d0d6bc76
To: Bin Liu <b-liu@ti.com>, Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Chen-Yu Tsai <wens@kernel.org>, Jernej Skrabec <jernej.skrabec@gmail.com>, 
 Samuel Holland <samuel@sholland.org>
Cc: regressions@lists.linux.dev, Zijun Hu <zijun.hu@oss.qualcomm.com>, 
 Chanwoo Choi <cw00.choi@samsung.com>, Maxime Ripard <mripard@kernel.org>, 
 linux-usb@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-sunxi@lists.linux.dev, linux-kernel@vger.kernel.org, 
 Rajan Yadav <rajanyadav0307@gmail.com>, Hans de Goede <hansg@kernel.org>, 
 stable@vger.kernel.org, Sashiko <sashiko-bot@kernel.org>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797317872; l=2471;
 i=rajanyadav0307@gmail.com; s=20261103; h=from:subject:message-id;
 bh=reb/vIwnol7deabFOorJDOWRyw/3Z4+2y8qSRkIiyKg=;
 b=mI1KZThMAlZ8nK3VyUn4Z7mHYk5O3vTm8dePi7hevK858T5iwM4EGq3HcjgJUEPtyVmHEYOx1
 DK3sT8WWd8DD4XKBBUcV1+6EnEBhY+QYma1xvum/9MzWGLSvHbUvEcM
X-Developer-Key: i=rajanyadav0307@gmail.com; a=ed25519;
 pk=4ZPeiP5qrv2b44q/Obxi2koUS70Q6npbttJnpUoTlgg=
X-Endpoint-Received: by B4 Relay for rajanyadav0307@gmail.com/20261103 with auth_id=1391
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series fixes three bugs in the sunxi musb glue:

1. Unbinding the glue gives a use-after-free in devm_usb_phy_release(),
   a regression since v6.12 (commit 498dbd9aea20). Patch 1 fixes it the
   same way as the mediatek fix, commit 9e849380e3f8 in usb-next.

2. After the musb-hdrc child is unbound and bound again, the PHY can be
   powered off a second time, because sunxi_musb_exit() leaves the
   PHY_ON flag set. Patch 2 fixes it. It comes before patch 3, because
   the bug can only happen once the child can be bound again.

3. Binding the musb-hdrc child again fails with -EEXIST, because the
   extcon notifier is not unregistered when the child unbinds. Patch 3
   fixes it.

Tested on a KickPi K5C (Allwinner A133) with KASAN: patches 1 and 3 on
v7.4-rc1, patch 2 on v7.4-rc7 with the whole series applied. Glue
unbind/bind was not tested on v7.4-rc7. Patches 2 and 3 were only
tested on top of patch 1.

Signed-off-by: Rajan Yadav <rajanyadav0307@gmail.com>
---
Changes in v3:
- New patch 2, for the issue Sashiko reported on v2.
- Patch 3 (was 2/2): no code changes; one context line differs because
  of the new patch 2.
- Link to v2: https://patch.msgid.link/20261214-musb-sunxi-unbind-v2-0-a763be8ed68b@gmail.com

Changes in v2:
- Patch 2 (now patch 3): also cancel glue->work on the init error path
  (Sashiko).
- Rewrote the commit messages; moved the AI notes below the ---.
- Dropped the mediatek.c note; commit 9e849380e3f8 fixed it.
- Link to v1: https://patch.msgid.link/20261110-musb-sunxi-unbind-v1-0-d821584fc4a4@gmail.com

I used Claude Code (Anthropic, Opus 5.5) on this series.
It found the causes of bugs 1 and 3, wrote the fixes and the tests,
and ran the error-path and v7.4-rc7 tests on my K5C. Sashiko found
bug 2. Claude also corrected the v3 messages and this cover letter.
I reviewed the code and ran the first v7.4-rc1 tests.

---
Rajan Yadav (3):
      usb: musb: sunxi: Unregister the generic PHY after dropping its reference
      usb: musb: sunxi: Clear the PHY_ON flag in sunxi_musb_exit()
      usb: musb: sunxi: Unregister the extcon notifier in sunxi_musb_exit()

 drivers/usb/musb/sunxi.c | 49 +++++++++++++++++++++++++++++++++++-------------
 1 file changed, 36 insertions(+), 13 deletions(-)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261110-musb-sunxi-unbind-2ab4d0d6bc76

Best regards,
--  
Rajan Yadav <rajanyadav0307@gmail.com>

