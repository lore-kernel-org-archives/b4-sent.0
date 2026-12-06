From: Arun Iyengar <aiyengar1990@gmail.com>
Subject: [PATCH v7 0/2] media: verisilicon: Fix VDPU2 decoder error
 handling
Date: Sun, 06 Dec 2026 07:00:17 +0000
Message-Id: <20261206-vdpu2-errreset-v7-0-7229b820ade3@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/2XRwWrEIBAG4FdZPNeijmNMT32P0oPGcdfS3Syal
 ZYl716zpTQkl4Ef5vtl8M4K5USFvRzuLFNNJY2XFrqnAxtO7nIknkLLTAllpJTIa7jeFKecMxW
 auDXWdkJADw5YQ9dMMX09Ct/ef3O5+Q8apqVl2TilMo35+/FilcveX3m/La+SCx5tdFqANw7c6
 /Hs0ufzMJ7ZUl7Viiux46pxGzVFRDKBaMthzeWOQ+OiA4+EPgSjt1yvudlx3bjrEb0crG/XbTn
 +cyX0jmPjNKAXfefa9Ftu1nz3L9UsPAYNhKojgDWf5/kHFL5Bi/kBAAA=
X-Change-ID: 20261115-vdpu2-errreset-8688700393a3
To: Nicolas Dufresne <nicolas.dufresne@collabora.com>, 
 Benjamin Gaignard <benjamin.gaignard@collabora.com>, 
 Philipp Zabel <p.zabel@pengutronix.de>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Heiko Stuebner <heiko@sntech.de>, Jonas Karlman <jonas@kwiboo.se>, 
 Boris Brezillon <boris.brezillon@collabora.com>, 
 Hans Verkuil <hverkuil@kernel.org>
Cc: linux-media@vger.kernel.org, linux-rockchip@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Arun Iyengar <aiyengar1990@gmail.com>, stable@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796540418; l=3644;
 i=aiyengar1990@gmail.com; s=20261110; h=from:subject:message-id;
 bh=1X/q/zeusCOns4CmeSfRzgpYLUlhRTPFXQql6nwsPg4=;
 b=mLAwToDqHdwvKzIfln26FYJZVDcUhzDPCgzpAUqBaOyW4n2HNAR2InUBYfRN0KV8pZHsd1x7m
 boS/jf+QGXBCI0qWeRFAx7U8eYWYuGwFrHkjZwNad/CQ9f9d/3ehcF2
X-Developer-Key: i=aiyengar1990@gmail.com; a=ed25519;
 pk=zXpRgUTrhaFe6jLyPqbBy3ccfkj04w0g2690Wv3mg+0=
X-Endpoint-Received: by B4 Relay for aiyengar1990@gmail.com/20261110 with auth_id=1480
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The VDPU2 decoder reports failed decodes as done. After a buffer empty
interrupt it also stays enabled while the handler finishes the job; on
RK3588 it then read IOVA 0 into an IOMMU fault.

Patch 1: complete the job as done only on picture ready.
Patch 2: lay the handler out like hantro_g2_irq() and soft-reset a core
that is still enabled after an error.

Tested on Orange Pi 5 (RK3588S, VPU121) on 7.3 with these two patches,
KASAN and lockdep. Unpatched, an MPEG-2 request with an all-zero payload
leaves the IOMMU in page fault until reboot. Patched, two such requests
each raised buffer empty, the handler reset the decoder, both failed
within 4 ms with no IOMMU fault or timeout, and the next stream decoded
as on the unpatched kernel. 88 MPEG stream decodes are identical to the
unpatched kernel. Two of the 88 are 16x16 and 32x32, below the driver's
48x48 minimum: their output was garbage before and is unchanged, and
every frame now returns an error. 1300 + 186 error interrupts, no reset
timeout; an injected reset timeout failed one job, the next decoded
bit-exact. H.264 MR8_BT_B 25/25 and VP8 61/61 pass, JVT-AVC_V1 results are
unchanged. Buffer empty was hit with MPEG and H.264 streams; VP8 never
raised it. Bus errors and timeouts were only injected. Media next is
build-tested only. RK3328, RK3399, PX30 and RK3568 are untested.

Claude (Anthropic) wrote the code and messages; I reviewed every change.

Signed-off-by: Arun Iyengar <aiyengar1990@gmail.com>
---
Changes in v7:
- Patch 2: lay out the interrupt handler like the G2 one and cite its
  fix, commit 19c286b75507; no functional change (Nicolas)
- Rebased on media next
- Link to v6: https://patch.msgid.link/20261205-vdpu2-errreset-v6-0-efd43e527e33@gmail.com

Changes in v6:
- Patch 2: soft-reset only if DEC_E is still set, the bit G2 also
  tests; poll the reset bit every 1 us; log ASO errors; add Fixes
  (Sashiko)
- Link to v5: https://patch.msgid.link/20261204-vdpu2-errreset-v5-0-ec5b097a5b0b@gmail.com

Changes in v5:
- Patch 2: also reset and fail the job on buffer empty, dropping the
  keep-job branch (v2) and the DEC_E read (v3): on buffer empty the core
  does not reset itself and stays enabled waiting for stream a stateless
  job cannot supply, so keeping the job leaves a running decoder that can
  only end in a timeout (on RK3588 it read IOVA 0 into an IOMMU fault)
- Rebased on media next
- Link to v4: https://patch.msgid.link/20261126-vdpu2-errreset-v4-0-a955b1c8b119@gmail.com

Changes in v4:
- Patch 2: soft-reset the decoder after a bus, stream or ASO error
  or a timeout, before finishing the job (Nicolas)
- Rebased on media next
- Link to v3: https://patch.msgid.link/20261121-vdpu2-errreset-v3-0-073b5e5bdd64@gmail.com

Changes in v3:
- Patch 2: read DEC_E before clearing the status, as G2 does (Sashiko)
- Link to v2: https://patch.msgid.link/20261120-vdpu2-errreset-v2-0-8f4ef55e6dee@gmail.com

Changes in v2:
- Patch 2: no reset after an error; handle the interrupt like the G2
  handler instead (Nicolas)
- Link to v1: https://patch.msgid.link/20261119-vdpu2-errreset-v1-0-f8fa403b6a3a@gmail.com

---
Arun Iyengar (2):
      media: verisilicon: Don't report VDPU2 decoder errors as success
      media: verisilicon: Reset the VDPU2 decoder after an error

 .../media/platform/verisilicon/rockchip_vpu_hw.c   | 50 +++++++++++++++++++---
 1 file changed, 44 insertions(+), 6 deletions(-)
---
base-commit: fd568e1139cc43b39fad1108463d1f7681d82ce2
change-id: 20261115-vdpu2-errreset-8688700393a3

Best regards,
--  
Arun Iyengar <aiyengar1990@gmail.com>

