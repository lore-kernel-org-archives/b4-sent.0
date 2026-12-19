From: Jerome Berclaz <jerome.berclaz@proton.me>
Subject: [PATCH v3 0/5] media: tegra-vde: less cache maintenance, reject
 CABAC early
Date: Sat, 19 Dec 2026 14:18:07 -0800
Message-Id: <20261219-tegra-vde-fixes-v3-0-4ea951c0f2e2@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WNQQ7CIBBFr9KwFgMjaakr72FcUDq0mFgaQKJpe
 nehLjQxLl/mvzcLCegtBnKsFuIx2WDdlOGwq4ge1TQgtX1mAgxqzqGmEQevaOqRGvvAQI3BVhv
 Wys5Ikq3Z43bI0vny5nDvrqhjyZTFaEN0/rm9TLzs/tcTp4waJVSjeQ9C69PsXXTT/oak1BN8f
 ODtrw/Zx6ZWUnSSSdF8++u6vgCqM6IeAAEAAA==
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
 linux-kernel@vger.kernel.org, 
 Mauro Carvalho Chehab <mchehab+huawei@kernel.org>, 
 Jerome Berclaz <jerome.berclaz@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=5384;
 i=jerome.berclaz@proton.me; s=2026-11; h=from:subject:message-id;
 bh=VlKW7Eqb0vNoNhPNUqzF/ymUDfBacWnc7qMzW+k/KEg=;
 b=owGbwMvMwCVmvC9341tRgSLG02pJDNnqTEuLZhSY7vP/4dgZffDUjIanB7qT6wsPK5b4VzTbv
 tuSZ3uro5SFQYyLQVZMkYW1wTB1/gm2gEL9eYdg5rAygQxh4OIUgIn0XGP4p5N35Y/mtqniNt2W
 nzuOZTjNE/F/VRfn21j89Y5Jr2laNSPDusr8pbrHPVaW1f+SLXtW7Cj7e9fuO09v+V+eH7b3r0E
 TNwA=
X-Developer-Key: i=jerome.berclaz@proton.me; a=openpgp;
 fpr=058031659FC80650712F9EC233BE6DB1ED151072
X-Endpoint-Received: by B4 Relay for jerome.berclaz@proton.me/2026-11 with auth_id=1658
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

These patches came out of getting hardware H.264 playback working well on a
Tegra30 device (Microsoft Surface RT) with mpv and FFmpeg's V4L2 request
hwaccel. The decoder sits behind the SMMU there, so buffers use
vb2_dma_sg_memops with cached pages, and cache maintenance turned out to be
the largest kernel cost of playback.

Patches 1 and 2 fix videobuf2, and patch 4 depends on patch 1: new
MMAP buffers are zeroed through the CPU cache, and their first sync for
the device is skipped if userspace passes V4L2_BUF_FLAG_NO_CACHE_CLEAN
on the first QBUF, so dirty lines can be written back over the data the
device writes. Patch 1 fixes videobuf2-dma-sg, patch 2 the non-coherent
buffers of videobuf2-dma-contig. Patch 3 shrinks the default size of the
bitstream (OUTPUT) buffers, which vb2 cleans in full on every QBUF, from
2 MiB to half a raw frame. Patch 4 lets clients that never read decoded
frames through the CPU skip the capture-side sync with the existing
cache hint flags, as the MediaTek decoder already allows. Patch 5
rejects CABAC in try_ctrl, so that setting the controls fails right away
instead of the decode job failing later. Userspace that ignores buffer
error flags otherwise shows broken frames.

Tested on the Surface RT with the same patches on a 7.3.1-based kernel
(720p/1080p H.264, mpv and GStreamer; v4l2-compliance, bit-exact clip
and conformance runs). Patch 2 is not exercised there: tegra-vde allows
cache hints only behind the SMMU, where it uses videobuf2-dma-sg. On
720p playback, the v7/l2c210 cache maintenance functions had been about
21% of all CPU samples in the decoding thread before patch 3.
Build-tested on media/next for ARM (tegra_defconfig, W=1), each patch
individually.

A follow-up RFC will add CABAC, weighted prediction and High profile
support on Tegra30, by parsing slice headers in software. With it,
patch 5's check only remains for SoCs without that support.

These patches were developed with the help of an AI assistant;
I have reviewed them and tested them on the device.

---
Changes in v3:
- Patch 1 reworked: the v2 version synced new buffers when mapping
  them, which on ARM32 (DMA_FROM_DEVICE = invalidate) discarded the
  zeroes and exposed stale memory through mmap(), and added a second
  sync for queues without cache hints. Map without a sync as before and
  ignore the hint on the first ->prepare() after the allocation instead.
  Fixes tag now points to dcf3bfe7c71d (Sashiko review of v2).
- New patch 2: the same fix for the non-coherent MMAP buffers of
  videobuf2-dma-contig.
- Patch 3: commit message said three quarters of a raw frame, it is
  half; sizeimage is now unsigned and capped at 8 MiB (a large request
  overflowed into a multi-GiB size); a resolution change with OUTPUT
  buffers allocated keeps their sizeimage (Sashiko review of v2).
- Dropped v2 patch 4 ("clean only the used part of the bitstream
  buffer"): it synced scatterlist segments with dma_sync_single_*() and
  set a private vb2_buffer field. A partial sync belongs in videobuf2
  and will be proposed separately (Sashiko review of v2).
- Patch 5: add Fixes tag (Sashiko review of v2).
- Patch 4 (was 3) unchanged.
- Link to v2: https://patch.msgid.link/20261219-tegra-vde-fixes-v2-0-e76a84b80847@proton.me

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

To: Marek Szyprowski <m.szyprowski@samsung.com>
To: Mauro Carvalho Chehab <mchehab@kernel.org>
To: Sergey Senozhatsky <senozhatsky@chromium.org>
To: Hans Verkuil <hverkuil@kernel.org>
To: Dmitry Osipenko <digetx@gmail.com>
To: Thierry Reding <thierry.reding@kernel.org>
To: Jonathan Hunter <jonathanh@nvidia.com>
Cc: Mauro Carvalho Chehab <mchehab+huawei@kernel.org>
Cc: linux-media@vger.kernel.org
Cc: linux-kernel@vger.kernel.org
Cc: linux-tegra@vger.kernel.org

---
Jerome Berclaz (5):
      media: videobuf2-dma-sg: do not skip the first sync of a new buffer
      media: videobuf2-dma-contig: do not skip the first sync of a new buffer
      media: tegra-vde: size the bitstream buffer from the frame size
      media: tegra-vde: allow cache hints on the capture queue
      media: tegra-vde: reject CABAC in the H.264 PPS control

 .../media/common/videobuf2/videobuf2-dma-contig.c  | 11 +++-
 drivers/media/common/videobuf2/videobuf2-dma-sg.c  | 11 +++-
 drivers/media/platform/nvidia/tegra-vde/v4l2.c     | 58 ++++++++++++++++++++--
 3 files changed, 75 insertions(+), 5 deletions(-)
---
base-commit: b7ac871daee981f1963f632586ff9b9d898ce5dd
change-id: 20261126-tegra-vde-fixes-ffe9cf098bf8

Best regards,
--  
Jerome Berclaz <jerome.berclaz@proton.me>

