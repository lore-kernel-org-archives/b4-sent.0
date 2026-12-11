From: Suyuan Wang <shyckless@gmail.com>
Date: Fri, 11 Dec 2026 16:13:05 +0000
Subject: [PATCH] clocksource/drivers/timer-ti-dm: Put clock on init_clock()
 error paths
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-ti-dm-systimer-v1-1-d5ecec474616@gmail.com>
X-B4-Tracking: v=1; b=H4sIABAhHGsC/yXMwQoCIRCA4VdZ5tyASgT2KtFhdxxrAi0cdynEd
 8+243f4/wbKRVjhPDUovInKMw/YwwR0n/ONUcIwOONO1lmLVTAk1I9WSVyQfJgN+SUeHcGIXoW
 jvPfh5fq3rsuDqf4u0PsXJxv/jHIAAAA=
X-Change-ID: 20261211-ti-dm-systimer-c9da0c9bf42c
To: daniel.lezcano@kernel.org, tglx@kernel.org
Cc: linux-kernel@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797005585; l=1326;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=DL3KPfFDOs21BOqEHcMV8+eJMnRj//iEJrYhzFd5lmk=;
 b=WF8Pg7wbAM85nR1gcWOI3euKgpJ3nlq8K+gOsFwawFxPJZ7syo42FyGssPTJX4sf0P/5CQQu1
 SgwIf+XWE9ZB7fTPXxihPti3A+B3e/Q6qx2RFIgufQI5r24JIgnlNzP
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

dmtimer_systimer_init_clock() gets the clock with of_clk_get_by_name().
If clk_prepare_enable() fails, or if the clock rate is 0, the function
returns an error but keeps the clock reference.

Call clk_put() on both error paths.

Found with a static analysis tool and checked by hand.

Fixes: 52762fbd1c47 ("clocksource/drivers/timer-ti-dm: Add clockevent and clocksource support")
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
Compile tested on arm (W=1). I don't have the hardware.
---
 drivers/clocksource/timer-ti-dm-systimer.c | 5 ++++-
 1 file changed, 4 insertions(+), 1 deletion(-)

diff --git a/drivers/clocksource/timer-ti-dm-systimer.c b/drivers/clocksource/timer-ti-dm-systimer.c
index 3804c1234522..df8b6ac463dc 100644
--- a/drivers/clocksource/timer-ti-dm-systimer.c
+++ b/drivers/clocksource/timer-ti-dm-systimer.c
@@ -339,12 +339,15 @@ static int __init dmtimer_systimer_init_clock(struct dmtimer_systimer *t,
 		return PTR_ERR(clock);
 
 	error = clk_prepare_enable(clock);
-	if (error)
+	if (error) {
+		clk_put(clock);
 		return error;
+	}
 
 	r = clk_get_rate(clock);
 	if (!r) {
 		clk_disable_unprepare(clock);
+		clk_put(clock);
 		return -ENODEV;
 	}
 



