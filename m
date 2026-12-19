From: Jerome Berclaz <jerome.berclaz@proton.me>
Subject: [PATCH v2 0/5] media: tegra-vde: less cache maintenance, reject
 CABAC early
Date: Sat, 19 Dec 2026 12:07:57 -0800
Message-Id: <20261219-tegra-vde-fixes-v2-0-e76a84b80847@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WNQQ7CIBREr9L8td8AaWrrynuYLih8WkwsDSDRN
 NxdqGuXLzNvZodA3lKAa7ODp2SDdWsBcWpALXKdCa0uDIKJjnPRYaTZS0ya0Ng3BTSGBmXY0E+
 mh2Jtno6gSPfxx+E1PUjFOlMbiw3R+c9xmXjt/V9PHBka2cqL4lq0St0276Jbz0+CMef8BUoP9
 OjAAAAA
X-Change-ID: 20261126-tegra-vde-fixes-ffe9cf098bf8
To: Dmitry Osipenko <digetx@gmail.com>, 
 Marek Szyprowski <m.szyprowski@samsung.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Thierry Reding <thierry.reding@kernel.org>, 
 Jonathan Hunter <jonathanh@nvidia.com>
Cc: Hans Verkuil <hverkuil@kernel.org>, 
 Sergey Senozhatsky <senozhatsky@chromium.org>, 
 Nicolas Dufresne <nicolas.dufresne@collabora.com>, 
 linux-media@vger.kernel.org, linux-tegra@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Jerome Berclaz <jerome.berclaz@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=3449;
 i=jerome.berclaz@proton.me; s=2026-11; h=from:subject:message-id;
 bh=NHnYqVpJ5KQ91E0IDP8TbTP0kcu8abpW3e8IENMYNRo=;
 b=owGbwMvMwCVmvC9341tRgSLG02pJDNlqT1T5H86V2Fq+5Fu9xYRLa42/vVF9u1rI+CH7dEUZv
 wOat5dO6yhlYRDjYpAVU2RhbTBMnX+CLaBQf94hmDmsTCBDGLg4BWAieW4Mf+ViWbSbROtWPTm8
 jbni3e5TPa7KSZ0Ksk+m/VoZVNbgeYmR4c9THea8oKMCEQ/EGwLfri9P6nz7pPDYbJ3rs8y5Fsr
 kswMA
X-Developer-Key: i=jerome.berclaz@proton.me; a=openpgp;
 fpr=058031659FC80650712F9EC233BE6DB1ED151072
X-Endpoint-Received: by B4 Relay for jerome.berclaz@proton.me/2026-11 with auth_id=1658
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

These patches came out of getting hardware H.264 playback working well on a
Tegra30 device (Microsoft Surface RT) with mpv and FFmpeg's V4L2 request
hwaccel. The decoder sits behind the SMMU there, so buffers use
vb2_dma_sg_memops with cached pages, and cache maintenance turned out to be
the largest kernel cost of playback.

Patch 1 is a videobuf2-dma-sg fix that patch 3 depends on: new buffers
are zeroed through the CPU cache, and their first sync is skipped if
userspace passes V4L2_BUF_FLAG_NO_CACHE_CLEAN on the first QBUF, so dirty
lines could be written back over the decoded data. Patches 2 and 4 shrink
what gets cleaned for the bitstream (OUTPUT) buffers: a smaller default
size derived from the frame size, and cleaning only the bytes the
hardware reads instead of the whole buffer (FFmpeg allocates
width x height x 3/2, while a coded frame is usually a few KB). Patch 3
lets clients that never read decoded frames through the CPU skip the
capture-side sync with the existing cache hint flags, as the MediaTek
decoder already allows. Patch 5 rejects CABAC in try_ctrl, so that
setting the controls fails right away instead of the decode job failing
later. Userspace that ignores buffer error flags otherwise shows broken
frames.

Tested on the Surface RT with the same patches on a 7.3.1-based kernel
(720p/1080p H.264, mpv and GStreamer). On 720p playback, the v7/l2c210
cache maintenance functions had been about 21% of all CPU samples in the
decoding thread before patch 2. Build-tested on media/next for ARM
(tegra_defconfig, W=1), each patch individually.

A follow-up RFC will add CABAC, weighted prediction and High profile
support on Tegra30, by parsing slice headers in software. With it,
patch 5's check only remains for SoCs without that support.

These patches were developed with the help of an AI assistant;
I have reviewed them and tested them on the device.

---
Changes in v2:
- New patch 1: videobuf2-dma-sg syncs new buffers to the device when
  mapping them, so that a first QBUF with V4L2_BUF_FLAG_NO_CACHE_CLEAN
  cannot leave the dirty cache lines from __GFP_ZERO over decoded data
  (Sashiko review of v1).
- Patch 3: allow the cache hints only behind the SMMU; without it the
  buffers are write-combined dma-contig ones, and
  V4L2_MEMORY_FLAG_NON_COHERENT would hit a WARN in
  dma_alloc_noncontiguous() (Sashiko review of v1).
- Patch 5: the commit message and comment say that the driver, not the
  hardware, lacks CABAC support (the slice headers have to be parsed in
  software).
- Patches 2 and 4 unchanged.
- Link to v1: https://patch.msgid.link/20261126-tegra-vde-fixes-v1-0-fa4a7c1d24cc@proton.me

---
Jerome Berclaz (5):
      media: videobuf2-dma-sg: sync new buffers to the device when mapping them
      media: tegra-vde: size the bitstream buffer from the frame size
      media: tegra-vde: allow cache hints on the capture queue
      media: tegra-vde: clean only the used part of the bitstream buffer
      media: tegra-vde: reject CABAC in the H.264 PPS control

 drivers/media/common/videobuf2/videobuf2-dma-sg.c |  8 +--
 drivers/media/platform/nvidia/tegra-vde/v4l2.c    | 77 ++++++++++++++++++++++-
 2 files changed, 79 insertions(+), 6 deletions(-)
---
base-commit: b7ac871daee981f1963f632586ff9b9d898ce5dd
change-id: 20261126-tegra-vde-fixes-ffe9cf098bf8

Best regards,
--  
Jerome Berclaz <jerome.berclaz@proton.me>

