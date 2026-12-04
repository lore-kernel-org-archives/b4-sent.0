From: Arun Iyengar <aiyengar1990@gmail.com>
Subject: [PATCH v3 0/4] media: verisilicon: Check the CAPTURE buffer size
 when a decode job starts
Date: Fri, 04 Dec 2026 06:37:40 +0000
Message-Id: <20261204-hantro-dec-size-check-v3-0-06a758c784e7@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4WQwQ6CMBBEf4X07Bp2gYqe/A/jAcoCVQFtgaiEf
 7eAiV6Mx9nMvpnMICwbzVbsvEEY7rXVTe1EsPKEKpO6YNCZ04J8kohI4I6taSBjBVY/GVTJ6gx
 5nIQpxRuSkRTu92o41/eZezgu2nbpiVU7wSZHqW3bmMcc3OPk+5fRIyBwlCPGfiopyvdFlejLW
 jWVmDJ6+lDID35RCHzYhqkMlGNgEn5TxqWq4Vvnlmjf/cfxBYQ8nP0nAQAA
X-Change-ID: 20261112-hantro-dec-size-check-f8a4b2872656
To: Nicolas Dufresne <nicolas.dufresne@collabora.com>, 
 Benjamin Gaignard <benjamin.gaignard@collabora.com>, 
 Philipp Zabel <p.zabel@pengutronix.de>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Hans Verkuil <hverkuil@kernel.org>, 
 Andrzej Pietrasiewicz <andrzej.p@collabora.com>
Cc: Sascha Hauer <s.hauer@pengutronix.de>, 
 Tharit Tangkijwanichakul <tharitt97@gmail.com>, linux-media@vger.kernel.org, 
 linux-rockchip@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Arun Iyengar <aiyengar1990@gmail.com>, stable@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796366261; l=3936;
 i=aiyengar1990@gmail.com; s=20261110; h=from:subject:message-id;
 bh=AnmcDpSh4a0ICFWpv7bCIJNR2fZkmfcDN6qrm/d/3aA=;
 b=xIsvKBCuMMnLt1RGCi1TnT6KmypjRcHXpUMcpazM2PVrSKYL2s1H9AfyeQs1+Kiw0MiaJAWFb
 J7rI1sOdMuaD9RYr7F8jkA+zmnV8WRLHVjx7v2s3cyyaQ9Y8m+Pf5+J
X-Developer-Key: i=aiyengar1990@gmail.com; a=ed25519;
 pk=zXpRgUTrhaFe6jLyPqbBy3ccfkj04w0g2690Wv3mg+0=
X-Endpoint-Received: by B4 Relay for aiyengar1990@gmail.com/20261110 with auth_id=1480
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The CAPTURE format of a Hantro decoder can grow while CAPTURE buffers
are queued. Patch 1 refuses a job whose CAPTURE buffer is now too small,
patch 2 a reference that is. Patch 3 makes the G1 VP8 missing-reference
fallback use the decoder buffer, and patch 4 fails a job whose decoder
buffer could not be allocated instead of programming address 0.

AV1 reads the primary reference's segmentation map at the current
format's offset; "media: verisilicon: av1: Fix two reference reads"
fixes that [1]. HEVC (G2) references are not checked: I have no G2
hardware.

device_run() does not hold the queue lock, so S_FMT can still change the
format after the check.

Tested on an Orange Pi 5 (RK3588S) with the series ported to a 7.3-based
tree, where patches 1 and 4 check in device_run() as that tree lacks
Sascha's ->run() rework. A picture decoded into a 640x368 buffer, the
format grown to 1920x1088, then a request naming it as reference: H.264,
VP8 and MPEG-2 refuse the reference and complete the request with no
IOMMU fault. MPEG-2 needs "media: verisilicon: Fix VDPU2 decoder error
handling" v5 in the tree: without it the zero-filled test stream hangs
VPU121 (buffer empty) in its first request, before patch 2's code. A
forced decoder buffer allocation failure fails the job. fluster H.264,
VP8 and AV1 results are unchanged. Patch 3 is untested: no RK3588 path
uses the G1 post-processor. v3 was tested on the same tree plus that
VDPU2 fix.

[1] https://lore.kernel.org/r/20261119-b4-vpu981-av1-refs-v2-0-7c270158b20e@gmail.com
[2] https://lore.kernel.org/r/20261130-hantro-fixes-v3-2-5324f239c22e@gmail.com

Developed with Claude (Anthropic), which wrote the code and the commit
messages. I reviewed every change.

Signed-off-by: Arun Iyengar <aiyengar1990@gmail.com>
---
Changes in v3:
- Patch 1: the VP8 decoders read the picture size after the check
  (Sashiko).
- AV1 film grain off under-sizing the CAPTURE format (Sashiko) is fixed
  by "media: verisilicon: Set need_postproc before resetting the CAPTURE
  format" [2].
- Rebased on media next.
- Link to v2: https://patch.msgid.link/20261203-hantro-dec-size-check-v2-0-94b63c6251a4@gmail.com

Changes in v2:
- New patch 2: refuse references smaller than the CAPTURE format
  (Sashiko).
- Check in hantro_start_prepare_run() and use the ->run() error paths
  of Sascha Hauer's series, now in media next.
- New patch 3: G1 VP8 missing references use the decoder buffer.
- New patch 4: fail the job when the decoder buffer can't be allocated.
- Shorter commit message and notes.
- Link to v1: https://patch.msgid.link/20261112-hantro-dec-size-check-v1-1-e5f1180b625f@gmail.com

---
Arun Iyengar (4):
      media: verisilicon: Check the CAPTURE buffer size when a decode job starts
      media: verisilicon: Don't use a reference smaller than the CAPTURE format
      media: verisilicon: g1: vp8: Use the decoder buffer for missing references
      media: verisilicon: Fail the job if the decoder buffer can't be allocated

 drivers/media/platform/verisilicon/hantro_drv.c    | 35 ++++++++++++++++++++--
 .../platform/verisilicon/hantro_g1_mpeg2_dec.c     |  7 ++++-
 .../media/platform/verisilicon/hantro_g1_vp8_dec.c | 19 ++++++++----
 .../media/platform/verisilicon/hantro_g2_vp9_dec.c |  5 +++-
 drivers/media/platform/verisilicon/hantro_h264.c   |  5 +++-
 drivers/media/platform/verisilicon/hantro_hevc.c   |  4 ++-
 drivers/media/platform/verisilicon/hantro_hw.h     |  2 +-
 .../verisilicon/rockchip_vpu2_hw_mpeg2_dec.c       |  7 ++++-
 .../verisilicon/rockchip_vpu2_hw_vp8_dec.c         | 13 ++++++--
 .../verisilicon/rockchip_vpu981_hw_av1_dec.c       |  4 ++-
 10 files changed, 83 insertions(+), 18 deletions(-)
---
base-commit: 04b69b3a8acc04460cebf03820e2ee1ec77b549b
change-id: 20261112-hantro-dec-size-check-f8a4b2872656

Best regards,
--  
Arun Iyengar <aiyengar1990@gmail.com>

