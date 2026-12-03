From: Arun Iyengar <aiyengar1990@gmail.com>
Subject: [PATCH v2 0/3] iommu/rockchip: page fault and reset handling fixes
Date: Thu, 03 Dec 2026 02:38:00 +0000
Message-Id: <20261203-iommu-rockchip-faults-v2-0-40e11e3132ef@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4WNTQ6CMBBGr0K6dkwHUIwr7mFY9GeAUUpJC0RDu
 LuAB3D5kve9bxGRAlMU92QRgWaO7PsN0lMiTKv6hoDtxiKV6RURJbB3boLgzcu0PECtpm6MIA1
 SjibLyBZi2w6Ban4f3Uf14zjpJ5lxj+1Gy3H04XMcz7h7/z5mBAkarVWXIrda38rGKe7OxjtRr
 ev6BX9jIxrMAAAA
X-Change-ID: 20261110-iommu-rockchip-faults-0c1e41c33ed7
To: "Joerg Roedel (AMD)" <joro@8bytes.org>, Will Deacon <will@kernel.org>, 
 Robin Murphy <robin.murphy@arm.com>, Heiko Stuebner <heiko@sntech.de>, 
 Jeffy Chen <jeffy.chen@rock-chips.com>, Tomasz Figa <tfiga@chromium.org>
Cc: Simon Xue <xxm@rock-chips.com>, iommu@lists.linux.dev, 
 linux-arm-kernel@lists.infradead.org, linux-rockchip@lists.infradead.org, 
 linux-kernel@vger.kernel.org, Arun Iyengar <aiyengar1990@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796265480; l=1861;
 i=aiyengar1990@gmail.com; s=20261110; h=from:subject:message-id;
 bh=VlM6nvv6bE2mo4PRTBD4H58lsnLLEF2vi5gjYqMeDvo=;
 b=otyUFKSZRoaeqoXz3wuHgKza0iY8Y2JEj7Xyby/YCgF0SmOZK1+jXET+/M4mbUXjrSJBpakGI
 f9Syo+gmUetBDxbczUVjLzp1AZ3aV7O/wyPqr50vLdbSG82i2TBy/ek
X-Developer-Key: i=aiyengar1990@gmail.com; a=ed25519;
 pk=zXpRgUTrhaFe6jLyPqbBy3ccfkj04w0g2690Wv3mg+0=
X-Endpoint-Received: by B4 Relay for aiyengar1990@gmail.com/20261110 with auth_id=1480
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Fixes for the Rockchip IOMMU, found on an Orange Pi 5 (RK3588S) with
codec jobs that fault (Hantro VEPU121 JPEG encoder, rkvdec VDPU381):
the fault reports are rate-limited, FORCE_RESET had its poll period and
timeout swapped, and the stall/paging helpers skipped a bank whose
state differed from the other bank's.

The faulting encoder job itself is recovered by the Hantro series
"media: verisilicon: Recover the Rockchip VPUs from faults and
timeouts":
https://lore.kernel.org/r/20261113-hantro-robust-v3-0-82383c722ad2@gmail.com

Tested on the same board with bad JPEG encode jobs.

Developed with Claude (Anthropic), which wrote the code and the commit
messages. I reviewed every change.

Signed-off-by: Arun Iyengar <aiyengar1990@gmail.com>
---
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
Arun Iyengar (3):
      iommu/rockchip: Rate-limit the page fault reports
      iommu/rockchip: Fix the poll period and timeout of FORCE_RESET
      iommu/rockchip: Don't skip a bank whose state differs from the others

 drivers/iommu/rockchip-iommu.c | 82 ++++++++++++++++++++++++++++++------------
 1 file changed, 59 insertions(+), 23 deletions(-)
---
base-commit: 052bac98639386c83fc5d6d74a645fd993855fbc
change-id: 20261110-iommu-rockchip-faults-0c1e41c33ed7

Best regards,
--  
Arun Iyengar <aiyengar1990@gmail.com>

