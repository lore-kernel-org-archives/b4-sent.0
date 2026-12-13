From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Subject: [PATCH 0/7] Add MediaTek MT6983 VCP video decoding and encoding
Date: Sun, 13 Dec 2026 14:05:05 +0530
Message-Id: <20261213-aries-vcp-v1-0-29d691be3039@yahoo.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqAIBBA0avErBPSyqirRAuzqaaFhZYE0t3TW
 j74/AAOLaGDLgtg0ZOj3UTwPAO9KrMgoykaRCEkF7xkKuXM64O11VxzUchxkg3E/rA40/29+uG
 3u8YN9ZkG8DwvHRYCtG0AAAA=
X-Change-ID: 20261213-aries-vcp-94f51206bd67
To: Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Sumit Semwal <sumits@kernel.org>, 
 =?utf-8?q?Christian_K=C3=B6nig?= <christian.koenig@amd.com>, 
 Philipp Stanner <phasta@kernel.org>, Tiffany Lin <tiffany.lin@mediatek.com>, 
 Andrew-CT Chen <andrew-ct.chen@mediatek.com>, 
 Yunfei Dong <yunfei.dong@mediatek.com>
Cc: linux-media@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, dri-devel@lists.freedesktop.org, 
 linaro-mm-sig@lists.linaro.org, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150905; l=2655;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=Zb5v7kx9u1pop09jonLxUdAB8IzzCtIdUzjMnXyKjxM=;
 b=fD62aFukhCwOM7+WEnL7ackMa/nwDAQL49qS8WyKBZOHgIQewKfnzu+38OKmKIbXlAKpFwI7l
 3nuBwyLqChkCt7pYM3cWcdpKvPk6BdXmWK4xkE8GbRSr4/t1jEA2Z/4
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The video decoder and encoder of the MT6983 (Dimensity 9000) are
programmed by the firmware of the Video Companion Processor. Add the VCP
driver, a stateful V4L2 decoder for H.264 and VP9, and a VCP backend for
the mediatek vcodec encoder.

I used an LLM-based coding assistant to help write and split these
patches. I reviewed every change and tested them on the OnePlus Pad.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
Venkat Yadlapati (7):
      media: v4l2: Add the MediaTek MT21S tiled NV12 format
      dt-bindings: media: Add the MediaTek MT6983 video decoder engines
      dt-bindings: media: Add the MediaTek MT6983 video encoder engines
      dt-bindings: soc: mediatek: Add the MT6983 VCP
      soc: mediatek: Add the MT6983 VCP driver
      media: mediatek: Add the MT6983 VCP video decoder
      media: mediatek: vcodec: Add the MT6983 VCP encoder

 .../bindings/media/mediatek,mt6983-vdec.yaml       |  102 +
 .../bindings/media/mediatek,mt6983-venc.yaml       |   74 +
 .../bindings/soc/mediatek/mediatek,mt6983-vcp.yaml |   99 +
 .../userspace-api/media/v4l/pixfmt-yuv-planar.rst  |    5 +
 MAINTAINERS                                        |   17 +
 drivers/media/platform/mediatek/Kconfig            |   12 +
 drivers/media/platform/mediatek/Makefile           |    1 +
 .../media/platform/mediatek/mtk-vcp-vdec-h264.h    |  278 ++
 drivers/media/platform/mediatek/mtk-vcp-vdec.c     | 1649 +++++++++++
 .../mediatek/vcodec/common/mtk_vcodec_util.h       |    3 +
 .../platform/mediatek/vcodec/encoder/Makefile      |    1 +
 .../mediatek/vcodec/encoder/mtk_vcodec_enc.c       |   13 +-
 .../mediatek/vcodec/encoder/mtk_vcodec_enc_drv.c   |   61 +-
 .../mediatek/vcodec/encoder/mtk_vcodec_enc_drv.h   |    3 +
 .../platform/mediatek/vcodec/encoder/venc_drv_if.c |   10 +-
 .../platform/mediatek/vcodec/encoder/venc_drv_if.h |    1 +
 .../platform/mediatek/vcodec/encoder/venc_vcp_if.c |  176 ++
 drivers/media/v4l2-core/v4l2-ioctl.c               |    1 +
 drivers/soc/mediatek/Kconfig                       |   10 +
 drivers/soc/mediatek/Makefile                      |    1 +
 drivers/soc/mediatek/mtk-vcp.c                     | 2862 ++++++++++++++++++++
 include/linux/soc/mediatek/mtk-vcp.h               |  120 +
 include/linux/soc/mediatek/mtk_sip_svc.h           |    4 +
 include/uapi/linux/videodev2.h                     |    1 +
 24 files changed, 5494 insertions(+), 10 deletions(-)
---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261213-aries-vcp-94f51206bd67

Best regards,
--  
Venkat Yadlapati <venkat.yadlapati@yahoo.com>

