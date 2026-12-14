From: Han Gao <gaohan@iscas.ac.cn>
Date: Mon, 14 Dec 2026 17:59:00 +0800
Subject: [PATCH 3/6] clocksource/drivers/timer-riscv: Mark the clock event
 device as per-CPU
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-b4-sg2042-stimer-v1-3-1b6fd4be939c@iscas.ac.cn>
References: <20261214-b4-sg2042-stimer-v1-0-1b6fd4be939c@iscas.ac.cn>
In-Reply-To: <20261214-b4-sg2042-stimer-v1-0-1b6fd4be939c@iscas.ac.cn>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Chen Wang <chen.wang@linux.dev>, 
 Inochi Amaoto <inochiama@gmail.com>, Paul Walmsley <pjw@kernel.org>, 
 Palmer Dabbelt <palmer@dabbelt.com>, Albert Ou <aou@eecs.berkeley.edu>, 
 Alexandre Ghiti <alex@ghiti.fr>, Arnd Bergmann <arnd@arndb.de>, 
 Guo Ren <guoren@kernel.org>, Daniel Lezcano <daniel.lezcano@kernel.org>, 
 Thomas Gleixner <tglx@kernel.org>, Han Gao <gaohan@iscas.ac.cn>, 
 Peter Zijlstra <peterz@infradead.org>
Cc: Chen Wang <unicorn_wang@outlook.com>, 
 Inochi Amaoto <inochiama@outlook.com>, devicetree@vger.kernel.org, 
 linux-riscv@lists.infradead.org, sophgo@lists.linux.dev, 
 linux-kernel@vger.kernel.org, Icenowy Zheng <uwu@icenowy.me>, 
 Yao Zi <me@ziyao.cc>, Han Gao <rabenda.cn@gmail.com>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797242344; l=1054;
 i=gaohan@iscas.ac.cn; s=20261021; h=from:subject:message-id;
 bh=DRkEc+ZN8zuMQKpphOP4Sx1Km3Qharay1x0eBhLL++s=;
 b=/KWNUd2tCXkOOgNHfZmx68mTJ1OBT5eqYWClflm8BM/+ajq7fDrEk4RbyOEbUpJxm41UPaBfZ
 O+XX2XqOFwxDXgrJeQREiD68dFXawDiCMGYZIiufGZzrb12ScDOiWF5
X-Developer-Key: i=gaohan@iscas.ac.cn; a=ed25519;
 pk=J8WHEK3filS86QaCaIHDGafqhxKyQ4K7+vFgRirTIiY=
X-Endpoint-Received: by B4 Relay for gaohan@iscas.ac.cn/20261021 with auth_id=1262
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The clock event device only programs the timer of its own CPU. Set
CLOCK_EVT_FEAT_PERCPU so that it does not become the broadcast device
when another device replaces it.

Signed-off-by: Han Gao <gaohan@iscas.ac.cn>
---
 drivers/clocksource/timer-riscv.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/clocksource/timer-riscv.c b/drivers/clocksource/timer-riscv.c
index b310e6721fac774adf45f6e1aee00e490e66fb7a..c1e1b38f67c24f16b731d15b569e4b392e65c9ec 100644
--- a/drivers/clocksource/timer-riscv.c
+++ b/drivers/clocksource/timer-riscv.c
@@ -71,7 +71,7 @@ static int riscv_clock_shutdown(struct clock_event_device *evt)
 static unsigned int riscv_clock_event_irq;
 static DEFINE_PER_CPU(struct clock_event_device, riscv_clock_event) = {
 	.name			= "riscv_timer_clockevent",
-	.features		= CLOCK_EVT_FEAT_ONESHOT,
+	.features		= CLOCK_EVT_FEAT_ONESHOT | CLOCK_EVT_FEAT_PERCPU,
 	.rating			= 100,
 	.set_next_event		= riscv_clock_next_event,
 	.set_state_shutdown	= riscv_clock_shutdown,

-- 
2.47.3

