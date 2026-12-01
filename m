From: Arun Iyengar <aiyengar1990@gmail.com>
Subject: [PATCH 0/5] media: staging: cedrus: bound and check the bit reader
 setup
Date: Tue, 01 Dec 2026 15:26:56 +0000
Message-Id: <20261201-b4-cedrus-bitreader-v1-0-678ded51faf1@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMMQ7CMAxG4atUnrFEogharoIYkvgvmKEgu0VIV
 e9OgPEb3lvJYQqnU7eS4aWuj6kh7DqqtzxdwSrNFPfxEELsuSSuEFuci86GLDBOQ+5FxnIcEqi
 VT8Oo79/1fPnbl3JHnb8r2rYP828YsXcAAAA=
X-Change-ID: 20261128-b4-cedrus-bitreader-49a8ddfb794e
To: Maxime Ripard <mripard@kernel.org>, 
 Paul Kocialkowski <paulk@sys-base.io>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Chen-Yu Tsai <wens@kernel.org>, Jernej Skrabec <jernej.skrabec@gmail.com>, 
 Samuel Holland <samuel@sholland.org>, Hans Verkuil <hverkuil@kernel.org>
Cc: linux-media@vger.kernel.org, linux-staging@lists.linux.dev, 
 linux-arm-kernel@lists.infradead.org, linux-sunxi@lists.linux.dev, 
 linux-kernel@vger.kernel.org, Emmanuel Gil Peyrot <linkmauve@linkmauve.fr>, 
 Ezequiel Garcia <ezequiel@vanguardiasur.com.ar>, 
 Dmitry Osipenko <dmitry.osipenko@collabora.com>, 
 Nicolas Dufresne <nicolas.dufresne@collabora.com>, stable@vger.kernel.org, 
 Arun Iyengar <aiyengar1990@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796138816; l=1855;
 i=aiyengar1990@gmail.com; s=20261110; h=from:subject:message-id;
 bh=Esv4GGftyOz8FYPDqpYvx1D4chNrGvbZhiN7xyAHvTA=;
 b=rBAe3BQ+oAOLE7JsTCI38VZNFR/GKiDSJ1MKgrT0K+5HyGg2TG4GlNqriBBRb7fAmRIEPAKRH
 Qp0w847aOVRBr55KsgPY/CnWFV6T50c/HEovwLy2G6jYOQhiMhR9UEU
X-Developer-Key: i=aiyengar1990@gmail.com; a=ed25519;
 pk=zXpRgUTrhaFe6jLyPqbBy3ccfkj04w0g2690Wv3mg+0=
X-Endpoint-Received: by B4 Relay for aiyengar1990@gmail.com/20261110 with auth_id=1480
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Cedrus sets up each slice with its bit reader in device_run(), with
req_queue_mutex held when called from the request queue ioctl:

- patch 1: the H.264 bit skip can wait forever, hanging every close();
- patches 2-3: userspace bit offsets past the slice can lock up the SoC;
- patches 4-5: H.265 and VP8 ignore bit reader timeouts. Patch 4 is
  Dmitry Osipenko's 2022 v1 [1], rebased.

Tested on an Orange Pi Zero 2 (H616), 7.3 based kernel, with the bit
reader stalled by holding the VE's IOMMU masters in reset. Before: the
H.264 skip spun until a VE reset, H.265 offsets past the slice locked
up the board in 2 of 3 tries, VP8 decoded until the watchdog. After:
-EINVAL or one -ETIMEDOUT within 30 ms, no lockup in 9 tries, and 42
conformance decodes run afterwards match the control. On this base:
build only.

Developed with Claude (Anthropic) as a coding assistant; I reviewed and
tested it.

[1] https://lore.kernel.org/all/20220914150105.209484-1-dmitry.osipenko@collabora.com/

---
Arun Iyengar (5):
      media: staging: cedrus: h264: bound the wait for the bit skip
      media: staging: cedrus: h264: reject a slice header larger than the slice
      media: staging: cedrus: h265: reject a slice data offset past the slice
      media: staging: cedrus: h265: fail the job when the bit reader times out
      media: staging: cedrus: vp8: fail the job on a bit reader timeout

 drivers/staging/media/sunxi/cedrus/cedrus_h264.c |  31 +++--
 drivers/staging/media/sunxi/cedrus/cedrus_h265.c |  40 ++++--
 drivers/staging/media/sunxi/cedrus/cedrus_vp8.c  | 159 +++++++++++++----------
 3 files changed, 143 insertions(+), 87 deletions(-)
---
base-commit: 95c189b26efb07257888ccf9d873a5c366aafbc6
change-id: 20261128-b4-cedrus-bitreader-49a8ddfb794e

Best regards,
--  
Arun Iyengar <aiyengar1990@gmail.com>

