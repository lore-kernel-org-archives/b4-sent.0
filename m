From: Arun Iyengar <aiyengar1990@gmail.com>
Subject: [PATCH v2 0/2] media: verisilicon: Fix the VPU981 line stride and
 minimum size
Date: Sat, 05 Dec 2026 09:47:05 +0000
Message-Id: <20261205-av1-ref-stride-v2-0-e8bd05192673@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/12NQQ6CMBREr0L+2pq22IquvIdhUegHvhFq2ko0p
 He3wM7ly8y8WSCgJwxwLRbwOFMgN2WQhwLawUw9MrKZQXKphSg5M7NgHjsWoieL7KJLZbg8K20
 V5NErZ/TZhPd65/BuHtjG1bI2BgrR+e/2OIu1t8slP/3LM3GmbKW7RltdqerWj4aex9aNUKeUf
 nGVt/6+AAAA
X-Change-ID: 20261130-av1-ref-stride-9635a02756d5
To: Nicolas Dufresne <nicolas.dufresne@collabora.com>, 
 Benjamin Gaignard <benjamin.gaignard@collabora.com>, 
 Philipp Zabel <p.zabel@pengutronix.de>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Heiko Stuebner <heiko@sntech.de>, Hans Verkuil <hverkuil@kernel.org>
Cc: linux-media@vger.kernel.org, linux-rockchip@lists.infradead.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 stable@vger.kernel.org, Arun Iyengar <aiyengar1990@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796464026; l=1537;
 i=aiyengar1990@gmail.com; s=20261110; h=from:subject:message-id;
 bh=oghl50SpBHXI9efgYfgkz6cZSCEEHfVd4ZmIO8CydRs=;
 b=yxzMi+112YXFSi+1YDyHNrdsCEc1+RILhLZ2irgb+LJD/s0rRCYaBpyAvzEr62S+2GSDAIXo8
 HUAwsme/DsRDW+xdcLHmcY6qi3Xld/hHXJgqNKdtXAA9shV2D0FJziX
X-Developer-Key: i=aiyengar1990@gmail.com; a=ed25519;
 pk=zXpRgUTrhaFe6jLyPqbBy3ccfkj04w0g2690Wv3mg+0=
X-Endpoint-Received: by B4 Relay for aiyengar1990@gmail.com/20261110 with auth_id=1480
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Two cases where the format did not describe what the RK3588 AV1 decoder
writes: the 10-bit line stride, and frames narrower than 49 pixels.

Tested on an Orange Pi 5 (RK3588S), 7.3-based tree, under KASAN, against
libdav1d: 10-bit NV15_4L4 CAPTURE is bit-exact at widths 18, 36, 100,
200 and 328, with buffers of the reported sizeimage, and so is 10-bit
P010 through the post-processor at widths 200 and 328. No
AV1-TEST-VECTORS regression, av1-1-b10-23-film_grain-50 included.

Developed with Claude (Anthropic), which wrote the code and the commit
messages. I reviewed every change.

---
Changes in v2:
- 1/2: stable note: before 7d5e38c070e2, change the size check in
  rockchip_vpu981_av1_dec_prepare_run() to ref_fmt instead of dropping
  the hunk. Reported by Sashiko.
- Link to v1: https://patch.msgid.link/20261204-av1-ref-stride-v1-0-5d86fb6d6858@gmail.com

---
Arun Iyengar (2):
      media: verisilicon: Match the VPU981 line stride
      media: verisilicon: av1: Lower the VPU981 minimum size to 16x16

 drivers/media/platform/verisilicon/hantro.h          |  2 ++
 drivers/media/platform/verisilicon/hantro_av1.c      |  8 ++++----
 drivers/media/platform/verisilicon/hantro_v4l2.c     | 10 ++++++----
 drivers/media/platform/verisilicon/rockchip_vpu_hw.c | 10 ++++++----
 4 files changed, 18 insertions(+), 12 deletions(-)
---
base-commit: 95c189b26efb07257888ccf9d873a5c366aafbc6
change-id: 20261130-av1-ref-stride-9635a02756d5

Best regards,
--  
Arun Iyengar <aiyengar1990@gmail.com>

