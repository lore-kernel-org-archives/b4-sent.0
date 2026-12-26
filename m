From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sat, 26 Dec 2026 11:48:20 +0000
Subject: [PATCH 1/2] drm/exynos: fimd: Fix teardown ordering in
 fimd_remove()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-drm-exynos-fimd-fixes-v1-1-0926487bf05e@gmail.com>
References: <20261226-drm-exynos-fimd-fixes-v1-0-0926487bf05e@gmail.com>
In-Reply-To: <20261226-drm-exynos-fimd-fixes-v1-0-0926487bf05e@gmail.com>
To: sw0312.kim@samsung.com, krzk@kernel.org, simona@ffwll.ch, 
 airlied@gmail.com, inki.dae@samsung.com, alim.akhtar@samsung.com
Cc: linux-arm-kernel@lists.infradead.org, linux-samsung-soc@vger.kernel.org, 
 linux-kernel@vger.kernel.org, dri-devel@lists.freedesktop.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285699; l=1236;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=LMVGyQraX3+4O3C5f5Vu/JaBPfkalL6wLTTz3txWnBk=;
 b=V+O8XDwnZ4YvX7mzuY/c6TnTKWkc4sylbziaIBA2OEur7CljllGqYJYyy0diHAt1FsxrCk/Gt
 N8etUnBF13UCYL9vGXYBS66oXH/3IvzE7AU5osPjr/dSQVcqCvr/Ju/
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

fimd_remove() calls pm_runtime_disable() before component_del(), which
fails to invert fimd_probe() (pm_runtime_enable() followed by
component_add()).

component_del() invokes exynos_drm_unbind() ->
drm_atomic_helper_shutdown() -> fimd_atomic_disable(), which calls
pm_runtime_put_sync() (and fimd_dp_clock_enable() may call
pm_runtime_resume_and_get()/pm_runtime_put()). Running those after
pm_runtime_disable() leaves runtime PM and clocks inconsistent on
removal.

Call component_del() before pm_runtime_disable().

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 drivers/gpu/drm/exynos/exynos_drm_fimd.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/drivers/gpu/drm/exynos/exynos_drm_fimd.c b/drivers/gpu/drm/exynos/exynos_drm_fimd.c
index 60af868..1b05dc3 100644
--- a/drivers/gpu/drm/exynos/exynos_drm_fimd.c
+++ b/drivers/gpu/drm/exynos/exynos_drm_fimd.c
@@ -1292,9 +1292,9 @@ err_disable_pm_runtime:
 
 static void fimd_remove(struct platform_device *pdev)
 {
-	pm_runtime_disable(&pdev->dev);
-
 	component_del(&pdev->dev, &fimd_component_ops);
+
+	pm_runtime_disable(&pdev->dev);
 }
 
 static int exynos_fimd_suspend(struct device *dev)

-- 
2.98.0

