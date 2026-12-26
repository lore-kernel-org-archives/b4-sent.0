From: Jiang Tianyou <jiangtianyou189@gmail.com>
Subject: [PATCH 0/2] drm/exynos: dpi: Fix panel_node leak and panel ref
 lifetime
Date: Sat, 26 Dec 2026 11:48:28 +0000
Message-Id: <20261226-drm-exynos-dpi-lifecycle-v1-0-caa6323f5202@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/y2NWw6CMBQFt0Lut01oKS1hK4aPPm71Gh7agoEQ9
 m4VPyeZM2eHhJEwQVvsEPFNiaYxA78U4O5mvCEjnxlEKRQXQjEfB4brNk6J+SexngK6zfXIGsE
 rJW3NVR0gz58RA62/9LU7OS32gW7+9v5GxNeSP+dTA2sSMjcNA81tUTphnUatQ2NkPq+98qbSp
 pRNpoDae2lRSOiO4wPt0if/yAAAAA==
X-Change-ID: 20261226-drm-exynos-dpi-lifecycle-821364b5165f
To: sw0312.kim@samsung.com, krzk@kernel.org, inki.dae@samsung.com, 
 airlied@gmail.com, simona@ffwll.ch, alim.akhtar@samsung.com
Cc: dri-devel@lists.freedesktop.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-samsung-soc@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285709; l=963;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=28sCn+u/91Ec5vi1pZdJEMJX0pr2coOmGi7F2yFX9yE=;
 b=iqhS8GXDI6iIwYGAbp+Ye0+DP7TMXTSxmwOVx5nMfETkLC4eXTQvn5sL4Ncemun6IA7AZL3E1
 b+oRP00RQ4xCTSBt5H2mTkXupXf/uCGBst6v0XD/Ds7yDoP1xrv7DS9
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Two resource-lifetime fixes in drivers/gpu/drm/exynos/exynos_drm_dpi.c:

1. Release ctx->panel_node with of_node_put() on all exit paths of
   exynos_dpi_probe().
2. Tie the ctx->panel reference acquired in exynos_dpi_probe() to the
   device lifetime via devm_add_action_or_reset() instead of releasing
   it during component unbind in exynos_dpi_remove().

Testing:
- Compile-tested only on v7.4-rc7 (arm64 W=1 KCFLAGS=-Werror).

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
Jiang Tianyou (2):
      drm/exynos: dpi: Fix OF node refcount leak for panel_node
      drm/exynos: dpi: Tie panel reference lifetime to device probe

 drivers/gpu/drm/exynos/exynos_drm_dpi.c | 17 ++++++++++++++---
 1 file changed, 14 insertions(+), 3 deletions(-)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261226-drm-exynos-dpi-lifecycle-821364b5165f

Best regards,
--  
Jiang Tianyou <jiangtianyou189@gmail.com>

