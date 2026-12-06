From: Arun Iyengar <aiyengar1990@gmail.com>
Subject: [PATCH v3 0/4] iommu/rockchip: page fault and reset handling fixes
Date: Sun, 06 Dec 2026 01:17:50 +0000
Message-Id: <20261206-iommu-rockchip-faults-v3-0-c74f38a3b6eb@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4WNwQ6CMBAFf4X0bE23RTGe/A/jAdpFVoGSFhoN4
 d9t8aAX43GS92Zm5tERenbMZuYwkCfbR1CbjOmm7K/IyURmUsg9AAhOtusm7qy+64YGXpdTO3o
 uNGAOWik0BYvfwWFNj9V7vrzZT9UN9ZhkadGQH617ruEAafevEYALXoEx5a7ITVUdTteupHarb
 cdSI8iPRQr1yyKjJRcIgAqUxPrbsizLC0pF+doSAQAA
X-Change-ID: 20261110-iommu-rockchip-faults-0c1e41c33ed7
To: "Joerg Roedel (AMD)" <joro@8bytes.org>, Will Deacon <will@kernel.org>, 
 Robin Murphy <robin.murphy@arm.com>, Heiko Stuebner <heiko@sntech.de>, 
 Jeffy Chen <jeffy.chen@rock-chips.com>, Tomasz Figa <tfiga@chromium.org>
Cc: Simon Xue <xxm@rock-chips.com>, iommu@lists.linux.dev, 
 linux-arm-kernel@lists.infradead.org, linux-rockchip@lists.infradead.org, 
 linux-kernel@vger.kernel.org, Arun Iyengar <aiyengar1990@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796519870; l=2446;
 i=aiyengar1990@gmail.com; s=20261110; h=from:subject:message-id;
 bh=1pK+g1ixdHpkdd014++UAbHgQElKJq8XkiZSuwuRmWw=;
 b=h+BQmeDAnmEylvwW7dCSG4pieMt6NjNsrg95KzhLLzfK94BPnUFaEj85bQV+BN+YLYfWo95HC
 qDj48xUrRKZDiO1/xLSh/LSj5Xq9FpGK2wV/GexjAPPN/Q8wZxGAFjW
X-Developer-Key: i=aiyengar1990@gmail.com; a=ed25519;
 pk=zXpRgUTrhaFe6jLyPqbBy3ccfkj04w0g2690Wv3mg+0=
X-Endpoint-Received: by B4 Relay for aiyengar1990@gmail.com/20261110 with auth_id=1480
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Fixes for the Rockchip IOMMU, found on an Orange Pi 5 (RK3588S) with
codec jobs that fault (Hantro VEPU121 JPEG encoder, rkvdec VDPU381).

Patch 1 fails probe when an MMU bank cannot be mapped.
Patch 2 rate-limits the page fault reports, not BUS_ERROR.
Patch 3 fixes the swapped poll period and timeout of FORCE_RESET.
Patch 4 makes the stall and paging helpers work per bank.

The faulting encoder job itself is recovered by the Hantro series
"media: verisilicon: Recover the Rockchip VPUs from faults and
timeouts":
https://lore.kernel.org/r/20261113-hantro-robust-v3-0-82383c722ad2@gmail.com

Tested on the Orange Pi 5. In a page fault storm from bad JPEG encode
jobs the page fault reports are rate-limited (10 runs). With a
devicetree in which one of three banks cannot be mapped, probe fails.

Developed with Claude (Anthropic), which wrote the code and the commit
messages; I reviewed every change.

Signed-off-by: Arun Iyengar <aiyengar1990@gmail.com>
---
Changes in v3:
- New patch 1: fail probe if an MMU bank cannot be mapped.
- Patch 2: don't rate-limit BUS_ERROR (Joerg Roedel).
- Patch 4: rewrite the commit message, problem first (Joerg Roedel).
- Link to v2: https://patch.msgid.link/20261203-iommu-rockchip-faults-v2-0-40e11e3132ef@gmail.com

Changes in v2:
- Drop v1 patch 1 (log_iova() on a reset IOMMU): superseded by
  b62f4603b0d5 ("iommu/rockchip: do not walk the page tables of a
  disabled MMU").
- Drop v1 patch 5 (hold the master in a fault storm): it masked the
  fault interrupt, and Sashiko found races in it; the cause is fixed in
  the Hantro series above.
- Rebase on iommu next.
- Add a Fixes tag to the bank patch (Sashiko).
- Shorter commit messages and comments.
- Link to v1: https://patch.msgid.link/20261110-iommu-rockchip-faults-v1-0-b1dda574dbb8@gmail.com

---
Arun Iyengar (4):
      iommu/rockchip: Fail probe if an MMU bank cannot be mapped
      iommu/rockchip: Rate-limit the page fault reports
      iommu/rockchip: Fix the poll period and timeout of FORCE_RESET
      iommu/rockchip: Don't skip a bank whose state differs from the others

 drivers/iommu/rockchip-iommu.c | 79 ++++++++++++++++++++++++++++++------------
 1 file changed, 56 insertions(+), 23 deletions(-)
---
base-commit: 052bac98639386c83fc5d6d74a645fd993855fbc
change-id: 20261110-iommu-rockchip-faults-0c1e41c33ed7

Best regards,
--  
Arun Iyengar <aiyengar1990@gmail.com>

