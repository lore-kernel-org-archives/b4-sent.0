From: Suyuan Wang <shyckless@gmail.com>
Date: Thu, 10 Dec 2026 14:27:50 +0000
Subject: [PATCH 4/4] clocksource/drivers/sh_tmu: Disable clock on
 sh_tmu_setup() error paths
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-sh-timers-v1-4-b3725a0b28cd@gmail.com>
References: <20261210-sh-timers-v1-0-b3725a0b28cd@gmail.com>
In-Reply-To: <20261210-sh-timers-v1-0-b3725a0b28cd@gmail.com>
To: daniel.lezcano@kernel.org, tglx@kernel.org
Cc: niklas.soderlund+renesas@ragnatech.se, linux-kernel@vger.kernel.org, 
 damm@opensource.se, linux-renesas-soc@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796912867; l=1642;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=25y5n8xn1LArP728t9Ve0Oz952Qc/fNRSw2MyNiqQtg=;
 b=FH9fbdFTTL3wzHETOqp+rflANfspn1fv6T40fVg0pEHc5JE4dh6hCwg1sbqgqhItkaziLApj9
 4oL/RcBAvPSBYKIY3HViLU4i61mHh5MCmOgKxZD7t0W+aByliAAcc+e
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

Since commit b1278972b08e ("clocksource/drivers/sh_tmu: Always leave
device running after probe"), sh_tmu_setup() keeps the clock enabled
after reading the rate. The error paths after that point were not
updated. They jump to err_clk_unprepare, which unprepares the clock
while it is still enabled, so the enable count leaks.

Add an err_clk_disable label, like sh_cmt_setup() has, and use it for
the map failure and from err_unmap.

Found with a static analysis tool and checked by hand.

Fixes: b1278972b08e ("clocksource/drivers/sh_tmu: Always leave device running after probe")
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
 drivers/clocksource/sh_tmu.c | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/drivers/clocksource/sh_tmu.c b/drivers/clocksource/sh_tmu.c
index 763d42b6ffe7..049533b2ea03 100644
--- a/drivers/clocksource/sh_tmu.c
+++ b/drivers/clocksource/sh_tmu.c
@@ -542,7 +542,7 @@ static int sh_tmu_setup(struct sh_tmu_device *tmu, struct platform_device *pdev)
 	ret = sh_tmu_map_memory(tmu);
 	if (ret < 0) {
 		dev_err(&tmu->pdev->dev, "failed to remap I/O memory\n");
-		goto err_clk_unprepare;
+		goto err_clk_disable;
 	}
 
 	/* Allocate and setup the channels. */
@@ -570,6 +570,8 @@ static int sh_tmu_setup(struct sh_tmu_device *tmu, struct platform_device *pdev)
 err_unmap:
 	kfree(tmu->channels);
 	iounmap(tmu->mapbase);
+err_clk_disable:
+	clk_disable(tmu->clk);
 err_clk_unprepare:
 	clk_unprepare(tmu->clk);
 err_clk_put:

-- 
2.34.1

