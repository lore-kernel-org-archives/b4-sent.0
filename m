From: Arun Iyengar <aiyengar1990@gmail.com>
Subject: [PATCH v6 0/2] media: verisilicon: Fix VDPU2 decoder error
 handling
Date: Sat, 05 Dec 2026 06:51:23 +0000
Message-Id: <20261205-vdpu2-errreset-v6-0-efd43e527e33@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/2XPy2rDMBAF0F8JWldBr5HlrvofpQs9RolKEwfJE
 S3B/x45IdTYm4ELc+4wN1IwJyzkfXcjGWsqaTi3oN92xB/t+YA0hZaJYEJzzoHWcLkKijlnLDh
 So43pGJO9tJI0dMkY0++j8PPrmcvVfaMf55Z545jKOOS/x8XK571Xeb8ur5wyGk20ikmnrbQfh
 5NNP3s/nMhcXsWCC7bhonETFUYA1AFxzeWS8w2XjbNOOkBwIWi15mrJ9Yarxm0P4Lg3rn235vD
 PBVMbDo2jB8f6zrbplnyapjuGK1h7ugEAAA==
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796453484; l=2923;
 i=aiyengar1990@gmail.com; s=20261110; h=from:subject:message-id;
 bh=0h4MqftdtYBNSK78RD6wet/Iw2915Q28UyGTaL+oyiU=;
 b=vuJ6jbaEuEF3EOOTh277mM2bn9ox3NHgQrsZBXSTU2w9T/mfDPz5l1dVfrgb5F8Dm2X3xTupe
 kPOmhku/yKOCFMWorXVMfQE26c6BcpdH1OkSMwjWU3smZN0ZkjnMlEG
X-Developer-Key: i=aiyengar1990@gmail.com; a=ed25519;
 pk=zXpRgUTrhaFe6jLyPqbBy3ccfkj04w0g2690Wv3mg+0=
X-Endpoint-Received: by B4 Relay for aiyengar1990@gmail.com/20261110 with auth_id=1480
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The VDPU2 decoder reports failed decodes as done, and after an error
its interrupt handler can finish a job while the decoder may still be
active.

Tested on Orange Pi 5 (RK3588S, VPU121) with KASAN and lockdep: an
MPEG-2 request with an all-zero payload, run twice, raised buffer
empty; the handler reset the decoder, the request failed and the next
one completed, with no IOMMU fault or timeout. 88 MPEG stream decodes
are identical to the unpatched kernel. Two of the 88 are 16x16 and
32x32, below the driver's 48x48 minimum: their output was garbage before
and is unchanged, and every frame now returns an error. 1300 + 186 error
interrupts, no
reset timeout. H.264 MR8_BT_B 25/25 and VP8 61/61 pass, JVT-AVC_V1
results are unchanged.
Build-tested on media next. Buffer empty was hit with MPEG and H.264
streams; VP8 never raised it. RK3399 and RK3568 untested.

Developed with Claude (Anthropic), which wrote the code and the commit
messages. I reviewed every change.

Signed-off-by: Arun Iyengar <aiyengar1990@gmail.com>
---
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

 .../media/platform/verisilicon/rockchip_vpu_hw.c   | 39 ++++++++++++++++++++--
 1 file changed, 36 insertions(+), 3 deletions(-)
---
base-commit: d99d0a5a82f54a169b45b81a5da8a0985008a205
change-id: 20261115-vdpu2-errreset-8688700393a3

Best regards,
--  
Arun Iyengar <aiyengar1990@gmail.com>

