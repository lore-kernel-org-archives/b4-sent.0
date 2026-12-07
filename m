From: Robert Ijtsma <robertijtsma@gmail.com>
Subject: [PATCH 0/3] media: qcom: iris: add Iris 1 (VPU 1.0) and
 SM8150/SC8180X support
Date: Mon, 07 Dec 2026 19:58:46 +0100
Message-Id: <20261207-qcom-iris-sc8180x-v1-0-cea59ec42c95@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMwQ5DQBCA4VeROZtkdokuryIOrFEjQbvTikS8u
 20dv8P/H6AchBWq5IDAm6isS4RJE/BjuzwZpY8GS7Ywlh749uuMEkRRvTOOdsypLPqMS3J5C7F
 7BR5k/z/r5rZ+u4n95zeC87wAF2nY3HUAAAA=
X-Change-ID: 20261207-qcom-iris-sc8180x-4096d3e9084a
To: Bryan O'Donoghue <bod@kernel.org>, 
 Vikash Garodia <vikash.garodia@oss.qualcomm.com>, 
 Dikshita Agarwal <dikshita.agarwal@oss.qualcomm.com>, 
 Abhinav Kumar <abhinav.kumar@linux.dev>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Philipp Zabel <p.zabel@pengutronix.de>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: Dmitry Baryshkov <lumag@kernel.org>, linux-media@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Robert Ijtsma <robertijtsma@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796669928; l=2846;
 i=robertijtsma@gmail.com; s=20261122; h=from:subject:message-id;
 bh=0rrVCZ8TZgf1LzzGyyOxt0ZerU08nWUXYsJPT0/8lXI=;
 b=1UdbM1uXBwmmwhAZ0O1YmIc0oVA4c+UBAZw2L1RsK/HUIoG7lHKgHlDT9sIN8HVgljWhYtZbq
 wfazAqFSJctBmr9Qnni09gY5KJn0oSMLvYH7TsqlGejR8Gpblr+Uw9q
X-Developer-Key: i=robertijtsma@gmail.com; a=ed25519;
 pk=qiDyKVqFicxFIR5sB5m+p9SWPKL2/+mMoiQnUx0C9P0=
X-Endpoint-Received: by B4 Relay for robertijtsma@gmail.com/20261122 with auth_id=1604
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds mainline qcom-iris support for Qualcomm Iris 1 (VPU 1.0,
HW_VERSION 0x5010002f) found on SM8150 and SC8180X SoCs, along with its
Devicetree binding schema and the SC8180X SoC video-codec node:

1. dt-bindings: media: qcom,sm8150-iris: document SM8150 and SC8180X Iris VPU
   Documents "qcom,sm8150-iris" and "qcom,sc8180x-iris" (with fallback to
   "qcom,sm8150-iris"), covering the ARM9 controller AXI/AHB clocks
   (GCC_VIDEO_AXIC_CLK, VIDEO_CC_IRIS_AHB_CLK, VIDEO_CC_MVSC_CORE_CLK),
   MVS0 video codec slice (GCC_VIDEO_AXI0_CLK, VIDEO_CC_MVS0_CORE_CLK),
   three BCR resets, VENUS/VCODEC0 GDSCs, and MX/MMCX OPP domains.

2. media: qcom: iris: add Iris 1 (VPU 1.0) hardware and SM8150/SC8180X support
   Extends struct vpu_ops with optional boot_firmware, raise_interrupt,
   clear_interrupt, and prepare_pc callbacks so pre-VPU2 register layouts
   do not affect VPU2/VPU3/VPU4 code paths, and adds iris_vpu1_ops +
   sm8150_data (2 VPP pipes, H.264/HEVC/VP9 up to 8192x8192 / 138240 MBPF /
   3888000 MBPS, HFI Gen1 with firmware-queried internal buffer sizes).

3. arm64: dts: qcom: sc8180x: add Iris video codec node
   Adds the disabled iris: video-codec@aa00000 node and 200..533 MHz OPP
   table to sc8180x.dtsi so board device trees can supply their
   board-specific PIL memory-region and signed firmware-name.

Note for maintainers: Patch 3 touches arch/arm64/boot/dts/qcom/sc8180x.dtsi
and can be picked up separately via the Qualcomm arm64 DT tree once the
binding in Patch 1 is accepted.

Signed-off-by: Robert Ijtsma <robertijtsma@gmail.com>
---
Robert Ijtsma (3):
      dt-bindings: media: qcom,sm8150-iris: document SM8150 and SC8180X Iris VPU
      media: qcom: iris: add Iris 1 (VPU 1.0) hardware and SM8150/SC8180X support
      arm64: dts: qcom: sc8180x: add Iris video codec node

 .../bindings/media/qcom,sm8150-iris.yaml           | 179 +++++++++++
 arch/arm64/boot/dts/qcom/sc8180x.dtsi              |  86 ++++++
 drivers/media/platform/qcom/iris/Makefile          |   2 +
 drivers/media/platform/qcom/iris/iris_hfi_gen1.c   |  27 ++
 .../platform/qcom/iris/iris_platform_common.h      |   2 +
 .../media/platform/qcom/iris/iris_platform_vpu1.c  | 117 ++++++++
 drivers/media/platform/qcom/iris/iris_probe.c      |   4 +
 drivers/media/platform/qcom/iris/iris_vpu1.c       | 328 +++++++++++++++++++++
 drivers/media/platform/qcom/iris/iris_vpu_buffer.c |   5 +
 drivers/media/platform/qcom/iris/iris_vpu_buffer.h |   1 +
 drivers/media/platform/qcom/iris/iris_vpu_common.c |  21 ++
 drivers/media/platform/qcom/iris/iris_vpu_common.h |   5 +
 12 files changed, 777 insertions(+)
---
base-commit: 8fd1cd28e9f96e85d2381a046ba2519dbd46c606
change-id: 20261207-qcom-iris-sc8180x-4096d3e9084a

Best regards,
--  
Robert Ijtsma <robertijtsma@gmail.com>

