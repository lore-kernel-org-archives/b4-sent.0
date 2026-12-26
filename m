From: Jiang Tianyou <jiangtianyou189@gmail.com>
Subject: [PATCH 0/2] drm/exynos: fimd: Fix remove ordering and DPI bind
 error handling
Date: Sat, 26 Dec 2026 11:48:19 +0000
Message-Id: <20261226-drm-exynos-fimd-fixes-v1-0-0926487bf05e@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/y2Nyw6CMBBFf4XM2ialFlr4FcOij6nWpKAtGAzh3
 x3FzU1O7muDgjligb7aIOMrljiNBPWpAncz4xVZ9MQguGhrIVrmc2K4vsepsBCTJ1mxMKe5xtC
 hbToL1H1k/BlUvQwHl8Xe0c3fsX8i43Ohw/mIgTUFmZtSinNfcSesU6hU0EbSc+Nbb87KcKmJA
 irvpUUhYdj3Dxj2ZLPFAAAA
X-Change-ID: 20261226-drm-exynos-fimd-fixes-c808ef9eb59b
To: sw0312.kim@samsung.com, krzk@kernel.org, simona@ffwll.ch, 
 airlied@gmail.com, inki.dae@samsung.com, alim.akhtar@samsung.com
Cc: linux-arm-kernel@lists.infradead.org, linux-samsung-soc@vger.kernel.org, 
 linux-kernel@vger.kernel.org, dri-devel@lists.freedesktop.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285699; l=980;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=Qph1p+iaUN4ytSViRbC+wrne+ow3Rc+4C3SqfvmuP7E=;
 b=dJmG45M74Z01S/kVCsw5eiSBHMrbZ9H9ACMwmwuKSzqcMuK1QQ2v3tOkpulbBA7uZjwMYlEAH
 DK+xbpLq8iVAvsbV8fw/D2HXI5+kzWrTo78bgj/dIaFop8XT3KcsnIp
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Two small generic fixes in exynos_drm_fimd.c, mirroring the companion
Exynos7 DECON fixes submitted separately:

1. Call component_del() before pm_runtime_disable() in fimd_remove().
2. Propagate exynos_dpi_bind() errors from fimd_bind() without
   prematurely calling exynos_dpi_remove() (preserving the probe-owned
   ctx->panel reference).

Testing:
- Compile-tested only on v7.4-rc7 (arm64 W=1 KCFLAGS=-Werror).
- Not runtime unbind or error-injection tested.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
Jiang Tianyou (2):
      drm/exynos: fimd: Fix teardown ordering in fimd_remove()
      drm/exynos: fimd: Check exynos_dpi_bind() return value

 drivers/gpu/drm/exynos/exynos_drm_fimd.c | 11 +++++++----
 1 file changed, 7 insertions(+), 4 deletions(-)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261226-drm-exynos-fimd-fixes-c808ef9eb59b

Best regards,
--  
Jiang Tianyou <jiangtianyou189@gmail.com>

