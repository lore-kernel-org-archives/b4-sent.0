From: Suyuan Wang <shyckless@gmail.com>
Date: Thu, 10 Dec 2026 14:27:47 +0000
Subject: [PATCH 1/4] clocksource/drivers/sh_cmt: Disable runtime PM on
 probe failure
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-sh-timers-v1-1-b3725a0b28cd@gmail.com>
References: <20261210-sh-timers-v1-0-b3725a0b28cd@gmail.com>
In-Reply-To: <20261210-sh-timers-v1-0-b3725a0b28cd@gmail.com>
To: daniel.lezcano@kernel.org, tglx@kernel.org
Cc: niklas.soderlund+renesas@ragnatech.se, linux-kernel@vger.kernel.org, 
 damm@opensource.se, linux-renesas-soc@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796912867; l=1895;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=V1A7f4dnaKfEO9y3m/VLZHfp9JYg6wh6OExyS6im8Os=;
 b=Pp2CeD6HHYhLXHLQMV/eBXhRaHxwtO7fn0tEKhXDmTBfvr4b4arsxuf8lVARTUxOpfBuF1fhy
 yYxoTuUhDDJCCfpmSDOy25K3cMQ0BAjmg5kVnsx5Yeofk7T90nTEt+G
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

sh_cmt_probe() enables runtime PM for non-early devices at the start:

	pm_runtime_set_active(&pdev->dev);
	pm_runtime_enable(&pdev->dev);

If the kzalloc() or sh_cmt_setup() fails, probe returns without calling
pm_runtime_disable(). When probe runs again, for example after
-EPROBE_DEFER from clk_get(), pm_runtime_set_active() fails with -EAGAIN
because runtime PM is still enabled, and pm_runtime_enable() warns about
an unbalanced enable.

Disable runtime PM on these error paths. Early platform devices never
enabled it, so skip them like the enable path does.

Found with a static analysis tool and checked by hand.

Fixes: bad813831e29 ("sh: CMT: Basic runtime PM support")
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
 drivers/clocksource/sh_cmt.c | 13 ++++++++++---
 1 file changed, 10 insertions(+), 3 deletions(-)

diff --git a/drivers/clocksource/sh_cmt.c b/drivers/clocksource/sh_cmt.c
index 7977507f6ce3..b0e085f84ce5 100644
--- a/drivers/clocksource/sh_cmt.c
+++ b/drivers/clocksource/sh_cmt.c
@@ -1139,14 +1139,16 @@ static int sh_cmt_probe(struct platform_device *pdev)
 	}
 
 	cmt = kzalloc_obj(*cmt);
-	if (cmt == NULL)
-		return -ENOMEM;
+	if (!cmt) {
+		ret = -ENOMEM;
+		goto err_pm_disable;
+	}
 
 	ret = sh_cmt_setup(cmt, pdev);
 	if (ret) {
 		kfree(cmt);
 		pm_runtime_idle(&pdev->dev);
-		return ret;
+		goto err_pm_disable;
 	}
 	if (is_sh_early_platform_device(pdev))
 		return 0;
@@ -1156,6 +1158,11 @@ static int sh_cmt_probe(struct platform_device *pdev)
 		pm_runtime_irq_safe(&pdev->dev);
 
 	return 0;
+
+err_pm_disable:
+	if (!is_sh_early_platform_device(pdev))
+		pm_runtime_disable(&pdev->dev);
+	return ret;
 }
 
 static struct platform_driver sh_cmt_device_driver = {

-- 
2.34.1

