From: Alex Novak <alx.linux.dev@gmail.com>
Subject: [PATCH 0/2] drm/mediatek: mt8173: enable OVL SMI ID and RDMA
 direct-link ultra thresholds
Date: Sat, 02 Jan 2027 01:33:37 +0100
Message-Id: <20270102-mt8173-disp-qos-v1-0-7e7a764fc3d4@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMTQ5AMBBA4avIrE3SVqTiKmJBDUbir4NIxN0Vy
 2/x3gVCnkkgjy7wdLDwPAXoOALXV1NHyE0wGGWs0srguGXaJtiwLLjOglS1mbImTVztIFSLp5b
 P71iUv2WvB3Lbu4H7fgChHpREcwAAAA==
X-Change-ID: 20270102-mt8173-disp-qos-eaf807253cbc
To: Chun-Kuang Hu <chunkuang.hu@kernel.org>, 
 Philipp Zabel <p.zabel@pengutronix.de>, David Airlie <airlied@gmail.com>, 
 Simona Vetter <simona@ffwll.ch>, Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
Cc: dri-devel@lists.freedesktop.org, linux-mediatek@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, Alex Novak <alx.linux.dev@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798850017; l=1535;
 i=alx.linux.dev@gmail.com; s=20261226; h=from:subject:message-id;
 bh=1hhXGvNf2x9BZ6VwIj/MFSE1R8A8PrRrnajHrz1pTWw=;
 b=lE4Fl7zK7ZVr9o/5Bm34BfW9h670+CzE2BbdrD89yuYkxNNxm0W69Kofw0DgLnHviGLiERVbv
 7z76zevCi9IAzPa9g7DvRpryM4CSU4d1hZsGMBgcuhY1ukhYJrbYlBm
X-Developer-Key: i=alx.linux.dev@gmail.com; a=ed25519;
 pk=G7jVgBc7XKQx+3Ek60SH4eVBlzoE+8TqkQ686Par6xk=
X-Endpoint-Received: by B4 Relay for alx.linux.dev@gmail.com/20261226 with auth_id=2002
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On Xiaomi Mi Pad 3 (MT8176, using MT8173 compatible strings) driving a
1536x2048@60 dual-DSI panel, DISP_RDMA0 suffers FIFO underflows
(INT_STATUS bit 4 set, FIFO_LOG = 0) under concurrent 1080p60 hardware
video decode and scaling (mtk-mdp and mtk-vcodec).

This series addresses the display-side gaps:
  1. Enable .smi_id_en on MT8173 OVL so layer transactions carry SMI ID
     tags matching MT8167/MT8192/MT8195.
  2. Configure MT8173 DISP_RDMA0 direct-link ultra/pre-ultra GMC
     thresholds and matching FIFO output-valid threshold.

There is no code or build dependency on memory/mtk-smi, so the
companion patch configuring MT8173 SMI common/larb QoS and MMU1 bus
routing ("memory: mtk-smi: configure MT8173 common/larb QoS and MMU1
bus routing") is submitted separately to the memory-controller
maintainers. Together, both changes reduce DISP_RDMA0 underflows to 0
(FIFO_LOG stays at 275-279) both on cold boot and after deep
suspend/resume with 0 IOMMU/M4U faults.

Signed-off-by: Alex Novak <alx.linux.dev@gmail.com>
---
Alex Novak (2):
      drm/mediatek: ovl: enable SMI ID on MT8173
      drm/mediatek: rdma: configure direct-link ultra thresholds on MT8173

 drivers/gpu/drm/mediatek/mtk_disp_ovl.c  |  1 +
 drivers/gpu/drm/mediatek/mtk_disp_rdma.c | 47 ++++++++++++++++++++++++++++++++
 2 files changed, 48 insertions(+)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20270102-mt8173-disp-qos-eaf807253cbc

Best regards,
--  
Alex Novak <alx.linux.dev@gmail.com>

