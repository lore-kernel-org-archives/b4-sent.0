From: Arun Iyengar <aiyengar1990@gmail.com>
Subject: [PATCH v5 0/2] media: verisilicon: Fix VDPU2 decoder error
 handling
Date: Fri, 04 Dec 2026 06:34:40 +0000
Message-Id: <20261204-vdpu2-errreset-v5-0-ec5b097a5b0b@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/2XP3wrCIBiH4VsJjzP8n+uo+4gOdH5uRm2hS4rYv
 eeKYGyHP/ieV3yjBDFAQofNG0XIIYW+K0NuN6huTdcADq5sxAhTlFKJs7s/GIYYIyQYsFZa7wn
 hFTccFXSP4MPzGzydfzs97AXqYapMF21IQx9f3xczne7+8WoZzxQT7LU3gnCrDDfH5mbCdVf3N
 zTFM5txRlacFa69AC8lKAew5HzO6YrzwsmeWwnSOqfEkos5VysuCjeVlJbW2pbfzfk4jh+KcKZ
 rewEAAA==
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796366081; l=2722;
 i=aiyengar1990@gmail.com; s=20261110; h=from:subject:message-id;
 bh=ySxUAI06D9i3oxjen5abxXYH3B7pTR3PG3T8PbxMAGk=;
 b=kj/18xQ4Ue0N/aqq54Cn8s4hBUCO52buaqQwmU2wsQna1F51ONbBY+6aQxN/jBbbizAxZ+b11
 dQGr7UvVjLBCbBnUCxoXZSgSo7JGVgm8N8TiE4qX4uYvqziGLrPYqKt
X-Developer-Key: i=aiyengar1990@gmail.com; a=ed25519;
 pk=zXpRgUTrhaFe6jLyPqbBy3ccfkj04w0g2690Wv3mg+0=
X-Endpoint-Received: by B4 Relay for aiyengar1990@gmail.com/20261110 with auth_id=1480
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The VDPU2 decoder reports failed decodes as done, and after an error
its interrupt handler can finish a job while the decoder may still be
active.

Tested on Orange Pi 5 (RK3588S), v7.3-based KASAN kernel:
an MPEG-2 request with an all-zero payload raised the buffer empty
interrupt (status 0x41); the decoder was reset and the request failed
in 2-5 ms, with no IOMMU fault, interrupt storm or timeout. Decoder
timeouts over that run: 0, against 10 unpatched. 88 MPEG streams
decode identically to the unpatched kernel; MPEG-1 decoded three
times without a hang.
5 bus errors, 5 timeouts and 3 buffer empty interrupts, injected by a
test-only patch, each reset the decoder once and ended the job; the
next decode was bit-exact. 1097 resets in error-stream stress, no
watchdog; VP8 61/61 and H.264 conformance unchanged.
Build-tested on media next. Buffer empty was only triggered with
MPEG-2. RK3399 and RK3568 untested.

Developed with Claude (Anthropic), which wrote the code and the commit
messages. I reviewed every change.

Signed-off-by: Arun Iyengar <aiyengar1990@gmail.com>
---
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

 .../media/platform/verisilicon/rockchip_vpu_hw.c   | 37 ++++++++++++++++++++--
 1 file changed, 34 insertions(+), 3 deletions(-)
---
base-commit: d99d0a5a82f54a169b45b81a5da8a0985008a205
change-id: 20261115-vdpu2-errreset-8688700393a3

Best regards,
--  
Arun Iyengar <aiyengar1990@gmail.com>

