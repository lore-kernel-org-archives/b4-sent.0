From: Arun Iyengar <aiyengar1990@gmail.com>
Subject: [PATCH v3 0/5] media: verisilicon: Keep the CAPTURE format in line
 with the decoder
Date: Mon, 30 Nov 2026 21:53:01 +0000
Message-Id: <20261130-hantro-fixes-v3-0-5324f239c22e@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/12Nyw7CIBBFf6WZtRigz7jyP4wLoNN2jBUDlWia/
 rtQY1Jd3jv3nJnBoyP0cMhmcBjIk73FkO8yMIO69ciojRkkl5UQImexnJxlHT3RM6UM8qItZdV
 oiMjd4XqIxOn8yf6hL2im5EiLgfxk3Wv9F0TafdXFrzoIxpnSum5kVTRc4LEfFV33xo6Q1EFu4
 fIPlhHWHZpO81rlWG/hZVnePWb33vcAAAA=
X-Change-ID: 20261113-hantro-fixes-aace04d5268b
To: Nicolas Dufresne <nicolas.dufresne@collabora.com>, 
 Benjamin Gaignard <benjamin.gaignard@collabora.com>, 
 Philipp Zabel <p.zabel@pengutronix.de>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Andrzej Pietrasiewicz <andrzej.p@collabora.com>, 
 Hans Verkuil <hverkuil@kernel.org>, 
 Jernej Skrabec <jernej.skrabec@gmail.com>, 
 Ezequiel Garcia <ezequiel@vanguardiasur.com.ar>
Cc: linux-media@vger.kernel.org, linux-rockchip@lists.infradead.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Arun Iyengar <aiyengar1990@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796075583; l=2122;
 i=aiyengar1990@gmail.com; s=20261110; h=from:subject:message-id;
 bh=ZSZqlRrcrWKzhSHLWQqhgG8qM+NB2mvuAkeICBMFquY=;
 b=dn8KNBMuOljMpVLQ+KjG+OLGgPBZKxvq5XetNDwlw4JcFtWguaB0Dn0Nu4Bqf2PJHhkoPwaWq
 4re5ByZkl1mAFIiHIROClY6yLC14VIKRKVZxXPtiswgis7q6Q8ZPCfO
X-Developer-Key: i=aiyengar1990@gmail.com; a=ed25519;
 pk=zXpRgUTrhaFe6jLyPqbBy3ccfkj04w0g2690Wv3mg+0=
X-Endpoint-Received: by B4 Relay for aiyengar1990@gmail.com/20261110 with auth_id=1480
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Fixes for cases where the decoder writes past the CAPTURE format or an
auxiliary buffer, found by Sashiko on hantro-dec-size-check v1 [1].

Tested with AV1 on an Orange Pi 5 (RK3588S): CAPTURE format checks for
patches 2, 4 and 5; 64 10-bit vectors to NV12 bit-exact with libdav1d
for patch 3. VP8 and AV1 fluster on v2: no new failures. The overrun in
patch 1 was not reproduced. HEVC and VP9 (G2) are untested.

Developed with Claude (Anthropic), which wrote the code and the commit
messages. I reviewed every change.

[1] https://lore.kernel.org/r/20261112-hantro-dec-size-check-v1-1-e5f1180b625f@gmail.com

---
Changes in v3:
- New 3/5: size reference frames by the stream bit depth (Sashiko on v2 3/4)
- 5/5: drop the NULL check, v4l2_ctrl_new() now sets the handler error
- Reviewed-by from Benjamin on 1/5 and 2/5
- Rebased on media-committers next
- Link to v2: https://patch.msgid.link/20261115-hantro-fixes-v2-0-bfecfb07a3e7@gmail.com

Changes in v2:
- 3/4: also replace a native format when post-processing; second Fixes tag (Sashiko)
- 4/4: check the control returned by v4l2_ctrl_new_custom() (Sashiko)
- Shorter commit messages, fewer code comments
- Link to v1: https://patch.msgid.link/20261114-hantro-fixes-v1-0-abb78264801e@gmail.com

---
Arun Iyengar (5):
      media: verisilicon: Size the VP8 segment map for the largest frame
      media: verisilicon: Set need_postproc before resetting the CAPTURE format
      media: verisilicon: Size reference frames by the stream bit depth
      media: verisilicon: Keep the CAPTURE format at the stream's bit depth
      media: verisilicon: Set the bit depth again when its control is rewritten

 drivers/media/platform/verisilicon/hantro_drv.c  | 11 +++++++++--
 drivers/media/platform/verisilicon/hantro_v4l2.c | 23 ++++++++++++++++++-----
 drivers/media/platform/verisilicon/hantro_vp8.c  |  4 ++--
 3 files changed, 29 insertions(+), 9 deletions(-)
---
base-commit: 95c189b26efb07257888ccf9d873a5c366aafbc6
change-id: 20261113-hantro-fixes-aace04d5268b

Best regards,
--  
Arun Iyengar <aiyengar1990@gmail.com>

