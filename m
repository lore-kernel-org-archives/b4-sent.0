From: Ao Xu <ao.xu@amlogic.com>
Subject: [PATCH 00/20] (no cover subject)
Date: Fri, 18 Dec 2026 13:47:51 +0000
Message-Id: <20261218-meson-vpu-pipeline-v1-0-f693ed1dc1d9@amlogic.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAIc5JWsC/yXMQQqDMBBG4avIrB1oEijSq5Qu2uS3jmgMmSqCe
 HdjXX6L9zZSZIHSo9ooYxGVKRaYuiLfveMXLKGY7M3ejTUNj9Ap8pJmTpIwSAS7JiA4671xjkq
 YMlpZ/9Pn67LOnx7+d55o3w+aB3zedgAAAA==
X-Change-ID: 20261218-meson-vpu-pipeline-38ded32cc133
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Kevin Hilman <khilman@baylibre.com>, 
 Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>
Cc: dri-devel@lists.freedesktop.org, linux-amlogic@lists.infradead.org, 
 devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-kernel@vger.kernel.org, Ao Xu <ao.xu@amlogic.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797601674; l=5741;
 i=ao.xu@amlogic.com; s=20261218; h=from:subject:message-id;
 bh=k6Q00ULYotd9h5Sf1PzzTO7E9Sg6+j7LKiSBqoZJ/CU=;
 b=DCbaY9mmg3q2f8yjEA28WdfU08u9GtNetS5o+cGJSLiYXAQLBR4heUl1VhdnqJzSNrt5txRYv
 ujDbikJcIXHCF5t2VStMAwfqGEu9GcrcJJZFgKcXk0eskPGOatren/a
X-Developer-Key: i=ao.xu@amlogic.com; a=ed25519;
 pk=duGfCOpxaKU6Z7ie8DKxuMHm87VSiFTXpNSxnh6xZbQ=
X-Endpoint-Received: by B4 Relay for ao.xu@amlogic.com/20261218 with auth_id=1920
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series refactors the Amlogic Meson DRM driver to introduce a
block-based VPU pipeline framework.

The existing driver handles VPU hardware configuration across several
large source files, including meson_plane.c, meson_overlay.c,
meson_viu.c and meson_vpp.c. Hardware-specific operations and SoC
variations are spread across these files, making the driver increasingly
difficult to maintain and extend to newer SoCs.

The goal of this series is to separate hardware block implementations
from pipeline management and SoC-specific hardware descriptions,
while preserving the existing DRM atomic interfaces.

Design overview

The new framework introduces four main components:

1. RDMA
   The RDMA implementation is refactored to provide a more generic and
   maintainable register update mechanism.

   RDMA provides the register update mechanism used by the VPU pipeline
   to synchronize hardware configuration changes with vblank.

2. VPU blocks

   Each hardware block is represented by a common descriptor and
   operation interface.

   Individual blocks implement their own initialization, atomic
   checking, configuration, enable and disable operations.

   The initial implementation covers OSD MIF, OSD AFBC, OSD scaler,
   OSD blend, Video MIF, Video AFBC, Video scaler and VPP
   preblend/postblend.

3. VPU pipeline

   A pipeline describes how hardware blocks are organized and
   coordinated for a display pipeline.

   The framework manages block initialization, pipeline state,
   atomic checking and hardware updates.

   Block configuration is performed according to the pipeline
   topology, keeping the hardware programming sequence independent
   of the DRM plane and CRTC implementations.

4. SoC-specific descriptions

   Hardware capabilities, register offsets and pipeline topology
   are described through SoC-specific data structures.

   This separates SoC variations from common block implementations
   and provides a foundation for supporting additional Meson SoCs.

DRM integration

The final patches integrate the framework into the existing DRM driver.

Plane atomic operations populate the pipeline state with framebuffer,
source/destination geometry and blending information.

The CRTC manages the pipeline state through its atomic state lifecycle
and triggers pipeline atomic checking and hardware updates during
atomic commits.

The legacy plane and overlay hardware programming paths are replaced
by the corresponding VPU block implementations.

This refactoring aims to improve code organization, reduce
SoC-specific conditionals in common hardware paths and make future
hardware extensions easier to maintain.

Comments and suggestions are welcome.

Signed-off-by: Ao Xu <ao.xu@amlogic.com>
---
Ao Xu (20):
      dt-bindings: display: meson-vpu: allow RDMA interrupt
      drm/meson: Add RDMA channel management
      drm/meson: Add RDMA register buffer management
      drm/meson: Add RDMA channel hardware configuration
      arm64: dts: amlogic: add RDMA interrupt to VPU nodes
      drm/meson: introduce VPU block definitions
      drm/meson: introduce VPU pipeline definitions
      drm/meson: add common VPU block definitions
      drm/meson: introduce VPU pipeline framework
      drm/meson: add OSD MIF block
      drm/meson: add OSD AFBC block
      drm/meson: add OSD scaler block
      drm/meson: add OSD blend block
      drm/meson: add video MIF block
      drm/meson: add video AFBC block
      drm/meson: add video scaler block
      drm/meson: add VPP blend blocks
      drm/meson: describe SoC-specific VPU pipelines
      drm/meson: integrate VPU pipeline with planes
      drm/meson: integrate VPU pipeline with CRTC

 .../bindings/display/amlogic,meson-vpu.yaml        |  11 +-
 arch/arm64/boot/dts/amlogic/meson-g12-common.dtsi  |   4 +-
 arch/arm64/boot/dts/amlogic/meson-gx.dtsi          |   4 +-
 drivers/gpu/drm/meson/Makefile                     |  10 +-
 drivers/gpu/drm/meson/blocks/meson_block_common.h  | 240 +++++++
 drivers/gpu/drm/meson/blocks/meson_osd_afbc.c      | 426 ++++++++++++
 drivers/gpu/drm/meson/blocks/meson_osd_blend.c     |  87 +++
 drivers/gpu/drm/meson/blocks/meson_osd_mif.c       | 265 ++++++++
 drivers/gpu/drm/meson/blocks/meson_osd_scaler.c    | 254 +++++++
 drivers/gpu/drm/meson/blocks/meson_video_afbc.c    | 177 +++++
 drivers/gpu/drm/meson/blocks/meson_video_mif.c     | 233 +++++++
 drivers/gpu/drm/meson/blocks/meson_video_scaler.c  | 324 +++++++++
 drivers/gpu/drm/meson/blocks/meson_vpp_blend.c     | 143 ++++
 drivers/gpu/drm/meson/meson_block.h                | 135 ++++
 drivers/gpu/drm/meson/meson_crtc.c                 | 736 ++++----------------
 drivers/gpu/drm/meson/meson_crtc.h                 |  12 +
 drivers/gpu/drm/meson/meson_drv.c                  |  98 +--
 drivers/gpu/drm/meson/meson_drv.h                  | 104 +--
 drivers/gpu/drm/meson/meson_overlay.c              | 738 ++-------------------
 drivers/gpu/drm/meson/meson_pipeline.c             | 315 +++++++++
 drivers/gpu/drm/meson/meson_pipeline.h             | 113 ++++
 drivers/gpu/drm/meson/meson_plane.c                | 458 +++----------
 drivers/gpu/drm/meson/meson_rdma.c                 | 601 +++++++++++++++++
 drivers/gpu/drm/meson/meson_rdma.h                 |  34 +-
 drivers/gpu/drm/meson/meson_viu.c                  |  97 ---
 drivers/gpu/drm/meson/meson_vpu_data.c             | 202 ++++++
 26 files changed, 3906 insertions(+), 1915 deletions(-)
---
base-commit: 4ec6bc80cce1534fe02ad10f031a47952b7affa7
change-id: 20261218-meson-vpu-pipeline-38ded32cc133

Best regards,
--  
Ao Xu <ao.xu@amlogic.com>

