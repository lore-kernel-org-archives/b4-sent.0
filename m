From: Jiang Tianyou <jiangtianyou189@gmail.com>
Subject: [PATCH 0/3] drm/exynos: Fix decon7 teardown and bind error
 handling
Date: Sat, 26 Dec 2026 11:47:59 +0000
Message-Id: <20261226-drm-exynos-decon7-fixes-v1-0-96addf831c89@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/y2Nyw7CIBREf6W5a0laQCD9FdMFj4tiUlCgpqbpv
 4vW5cnMmdmgYA5YYOw2yPgKJaTYYDh1YG86XpEE1xhoT8VAqSAuzwTXd0yFOLQpSuLDioVw5pk
 UymhmFTT7kfEXNPkyHVwWc0dbv3P/Rsbn0i7rUQOjCxKb5jnUsestNVailF5p3r7PTjjNpO65a
 uRROscNUg7Tvn8A3EfcU8cAAAA=
X-Change-ID: 20261226-drm-exynos-decon7-fixes-43f3768ba3c8
To: sw0312.kim@samsung.com, alim.akhtar@samsung.com, inki.dae@samsung.com, 
 airlied@gmail.com, krzk@kernel.org, simona@ffwll.ch
Cc: dri-devel@lists.freedesktop.org, linux-samsung-soc@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285679; l=1405;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=Y0AOhbCFcGNx7WvQ4yw+p9oRUasy8itca4C5HW5KzAs=;
 b=/8BhPgfXrVrWtzouFeoqcjj2HF82CNBtfJr/UdNdv+WUYczW4yoLPBdZsR3u+PI0QxyW6GTl4
 LMsCD6fG/NDBDyqhZD2fCurHIxeM7xNN7xulXXY6eSfb4URAyDqOHW5
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This small 3-patch series fixes generic teardown ordering and bind error
handling bugs in the Exynos7 DECON and DPI DRM drivers:

1. Reorder decon_remove() and decon_probe() error teardown so
   component_del() runs first and the IRQ is freed via devm_free_irq()
   before disabling runtime PM and calling iounmap(ctx->regs).
2. Check exynos_dpi_bind() return value and call decon_ctx_remove(ctx)
   consistently on decon_bind() failure paths.
3. Call drm_encoder_cleanup() in exynos_dpi_bind() if
   exynos_drm_set_possible_crtcs() fails.

All patches are generic (no board-specific i80/TE/boot-fb changes).

Testing:
- Compile-tested on v7.4-rc7 (arm64 W=1 KCFLAGS=-Werror).
- Not runtime unbind/error-injection tested.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
Jiang Tianyou (3):
      drm/exynos: decon7: Fix teardown ordering in decon_remove()
      drm/exynos: decon7: Check exynos_dpi_bind() return and fix cleanup
      drm/exynos: dpi: Clean up encoder on possible_crtcs failure

 drivers/gpu/drm/exynos/exynos7_drm_decon.c | 31 ++++++++++++++++++++++--------
 drivers/gpu/drm/exynos/exynos_drm_dpi.c    |  4 +++-
 2 files changed, 26 insertions(+), 9 deletions(-)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261226-drm-exynos-decon7-fixes-43f3768ba3c8

Best regards,
--  
Jiang Tianyou <jiangtianyou189@gmail.com>

