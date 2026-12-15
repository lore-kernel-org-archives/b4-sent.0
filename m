From: Karp Arabachyan <karpacho8@gmail.com>
Subject: [PATCH 0/2] drm/mediatek: Two fixes for the bind order
Date: Tue, 15 Dec 2026 12:10:47 +0300
Message-Id: <20261215-mtk-drm-probe-order-v1-0-67d5723e5fba@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ7CIBBA0auQWTtJwbRBr2JcFBjtaApkoKZJ0
 7sXdfkW/29QSJgKXNUGQh8unGKDPinw0xifhByawXRm0Eb3ONc3BpkxS3KESQIJ9mdrL0bbMQw
 WWpmFHrz+rrf732VxL/L1u4J9PwACvJHEdwAAAA==
X-Change-ID: 20261215-mtk-drm-probe-order-53889218ad68
To: Chun-Kuang Hu <chunkuang.hu@kernel.org>, 
 Philipp Zabel <p.zabel@pengutronix.de>, David Airlie <airlied@gmail.com>, 
 Simona Vetter <simona@ffwll.ch>, Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
Cc: Rex-BC Chen <rex-bc.chen@mediatek.com>, dri-devel@lists.freedesktop.org, 
 linux-mediatek@lists.infradead.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, stable@vger.kernel.org, 
 Karp Arabachyan <karpacho8@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797325850; l=1854;
 i=karpacho8@gmail.com; s=20261214; h=from:subject:message-id;
 bh=ytv2DBlsQEpJU1x/JTSUsXptJvxfLstPzpBAgeY5zv0=;
 b=m37v/ly7pRlyr9j0jJWh2x7mGnrITOUaMksgKHxbs9TP12f8N7jsv76fIVtgy9IbnEeeZpakj
 +eM3G5ukbBgA+uwdTVOBZmlKQajKn7pnnjUh3xm0D39xmmdL10bO3cC
X-Developer-Key: i=karpacho8@gmail.com; a=ed25519;
 pk=isAeDsLzAggQuxLMx36bYb1MGG32Hqe0nigmU/noZRY=
X-Endpoint-Received: by B4 Relay for karpacho8@gmail.com/20261214 with auth_id=1881
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Two crashes in mtk_drm_bind() and the crtc it creates, found while
bringing up the display of the Samsung Galaxy A13 (SM-A137F, MT6768),
whose bootloader keeps its splash screen up when it starts Linux:

1. The OVL interrupt is left as the bootloader set it until vblank is
   first enabled, while the vblank callback is already registered
   before the crtc is initialized.

2. The bind goes on when the mutex device exists, whether or not its
   driver has bound.

Both were in our tree for the phone on v7.3, where the display binds
from the bootloader's state. The OVL patch is the same code there. The
mutex check ran there together with a second check in mtk_mutex_get(),
which is not part of this series. The series is rebased onto
next-20261214, where it builds without new warnings with W=1 (arm64)
and passes checkpatch --strict.

The MT6768 display support itself will come as a separate series.

How these patches were made: the fixes come from my port of Linux to
this phone, whose code Claude (an AI coding assistant by Anthropic)
and I write together. I decided what to fix and how, and tested the
fixes on the phone. The versions posted here are Claude's work: Claude
brought them to upstream standards, rebased them onto linux-next,
checked when each problem came in and wrote these messages. I have
read the code and I am responsible for them.

---
Karp Arabachyan (2):
      drm/mediatek: ovl: Disable the interrupt at probe
      drm/mediatek: Wait for the mutex driver to bind

 drivers/gpu/drm/mediatek/mtk_disp_ovl.c | 8 ++++++++
 drivers/gpu/drm/mediatek/mtk_drm_drv.c  | 8 ++++++++
 2 files changed, 16 insertions(+)
---
base-commit: 18bc3012f24ca15c0650f707cbaf55e49d3d64f8
change-id: 20261215-mtk-drm-probe-order-53889218ad68

Best regards,
--  
Karp Arabachyan <karpacho8@gmail.com>

