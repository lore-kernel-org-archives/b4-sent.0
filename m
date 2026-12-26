From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sat, 26 Dec 2026 11:48:00 +0000
Subject: [PATCH 1/3] drm/exynos: decon7: Fix teardown ordering in
 decon_remove()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-drm-exynos-decon7-fixes-v1-1-96addf831c89@gmail.com>
References: <20261226-drm-exynos-decon7-fixes-v1-0-96addf831c89@gmail.com>
In-Reply-To: <20261226-drm-exynos-decon7-fixes-v1-0-96addf831c89@gmail.com>
To: sw0312.kim@samsung.com, alim.akhtar@samsung.com, inki.dae@samsung.com, 
 airlied@gmail.com, krzk@kernel.org, simona@ffwll.ch
Cc: dri-devel@lists.freedesktop.org, linux-samsung-soc@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285679; l=3089;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=BO8r+sW2Rkb1Doc1Hr55qMj93FSOR+fUfz1SQ0yD/pQ=;
 b=4S3bkafXC+9W59xLWkicQNi5biqHVw9uTOW3FVyJnby0BLwGVMrvfJNrBw4IGw2g8RZqNHkyk
 L2om7UN8s6aCBJlrIpoYjEUtVfm8Rlk5JNe0BThOi/7ZtXqOwyyOhe8
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

decon_remove() currently disables runtime PM and calls iounmap() on
ctx->regs before calling component_del(). component_del() invokes
decon_unbind(), which calls decon_atomic_disable(ctx->crtc) and
decon_ctx_remove(ctx) against an already-unmapped register region and
disabled runtime PM.

In addition, the IRQ registered with devm_request_irq() is not released
until after decon_remove() (and the exynos_dpi_probe() failure path in
decon_probe()) has already unmapped ctx->regs, allowing an interrupt to
dereference unmapped MMIO memory.

Save the IRQ number in struct decon_context, call component_del() first
in decon_remove(), and explicitly release the IRQ with devm_free_irq()
before disabling runtime PM and unmapping ctx->regs. On the
decon_probe() error path after devm_request_irq() succeeds, release the
IRQ with devm_free_irq() before unmapping ctx->regs as well (after
pm_runtime_disable() if runtime PM was already enabled).

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 drivers/gpu/drm/exynos/exynos7_drm_decon.c | 18 +++++++++++++-----
 1 file changed, 13 insertions(+), 5 deletions(-)

diff --git a/drivers/gpu/drm/exynos/exynos7_drm_decon.c b/drivers/gpu/drm/exynos/exynos7_drm_decon.c
index 3ab5d35..fade2d6 100644
--- a/drivers/gpu/drm/exynos/exynos7_drm_decon.c
+++ b/drivers/gpu/drm/exynos/exynos7_drm_decon.c
@@ -68,6 +68,7 @@ struct decon_context {
 	struct clk			*eclk;
 	struct clk			*vclk;
 	void __iomem			*regs;
+	int				irq;
 	unsigned long			irq_flags;
 	bool				i80_if;
 	wait_queue_head_t		wait_vsync_queue;
@@ -732,11 +733,13 @@ static int decon_probe(struct platform_device *pdev)
 		goto err_iounmap;
 	}
 
-	ret =  platform_get_irq_byname(pdev, ctx->i80_if ? "lcd_sys" : "vsync");
+	ret = platform_get_irq_byname(pdev, ctx->i80_if ? "lcd_sys" : "vsync");
 	if (ret < 0)
 		goto err_iounmap;
 
-	ret = devm_request_irq(dev, ret, decon_irq_handler, 0, "drm_decon", ctx);
+	ctx->irq = ret;
+	ret = devm_request_irq(dev, ctx->irq, decon_irq_handler, 0,
+			       "drm_decon", ctx);
 	if (ret) {
 		dev_err(dev, "irq request failed.\n");
 		goto err_iounmap;
@@ -750,7 +753,7 @@ static int decon_probe(struct platform_device *pdev)
 	ctx->encoder = exynos_dpi_probe(dev);
 	if (IS_ERR(ctx->encoder)) {
 		ret = PTR_ERR(ctx->encoder);
-		goto err_iounmap;
+		goto err_free_irq;
 	}
 
 	pm_runtime_enable(dev);
@@ -764,6 +767,9 @@ static int decon_probe(struct platform_device *pdev)
 err_disable_pm_runtime:
 	pm_runtime_disable(dev);
 
+err_free_irq:
+	devm_free_irq(dev, ctx->irq, ctx);
+
 err_iounmap:
 	iounmap(ctx->regs);
 
@@ -774,11 +780,13 @@ static void decon_remove(struct platform_device *pdev)
 {
 	struct decon_context *ctx = dev_get_drvdata(&pdev->dev);
 
+	component_del(&pdev->dev, &decon_component_ops);
+
+	devm_free_irq(&pdev->dev, ctx->irq, ctx);
+
 	pm_runtime_disable(&pdev->dev);
 
 	iounmap(ctx->regs);
-
-	component_del(&pdev->dev, &decon_component_ops);
 }
 
 static int exynos7_decon_suspend(struct device *dev)

-- 
2.98.0

