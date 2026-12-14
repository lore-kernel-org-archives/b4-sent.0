From: Han Gao <gaohan@iscas.ac.cn>
Date: Mon, 14 Dec 2026 17:59:01 +0800
Subject: [PATCH 4/6] clocksource/drivers/timer-riscv: Let another driver
 handle the timer interrupt
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-b4-sg2042-stimer-v1-4-1b6fd4be939c@iscas.ac.cn>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797242344; l=2900;
 i=gaohan@iscas.ac.cn; s=20261021; h=from:subject:message-id;
 bh=B+1ZVbEAf9MavMIEjHjryWT63v64is3o1Hkij/2NhOY=;
 b=M5CIZ814/p5hYT8BssiBFTMWBxYWyw4TaakpPSqfaoDG7o/Hv5Gaz93rhMQI0KIbhVVmhjOhT
 1RGiCcm18CVDqctCGUL4M+bYP1PUrnwlfs/wPCQDvszy6sK59Qr/i04
X-Developer-Key: i=gaohan@iscas.ac.cn; a=ed25519;
 pk=J8WHEK3filS86QaCaIHDGafqhxKyQ4K7+vFgRirTIiY=
X-Endpoint-Received: by B4 Relay for gaohan@iscas.ac.cn/20261021 with auth_id=1262
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This driver requests the per-CPU supervisor timer interrupt. Add
riscv_timer_set_interrupt_handler() so that a driver with its own clock
event device can handle that interrupt.

Signed-off-by: Han Gao <gaohan@iscas.ac.cn>
---
 drivers/clocksource/timer-riscv.c | 33 ++++++++++++++++++++++++++++++++-
 include/clocksource/timer-riscv.h |  1 +
 2 files changed, 33 insertions(+), 1 deletion(-)

diff --git a/drivers/clocksource/timer-riscv.c b/drivers/clocksource/timer-riscv.c
index c1e1b38f67c24f16b731d15b569e4b392e65c9ec..1867776c2dd335ea40531f5358adae71f9e942be 100644
--- a/drivers/clocksource/timer-riscv.c
+++ b/drivers/clocksource/timer-riscv.c
@@ -32,6 +32,9 @@
 static DEFINE_STATIC_KEY_FALSE(riscv_sstc_available);
 static bool riscv_timer_cannot_wake_cpu;
 
+typedef void (*riscv_timer_handler_t)(void);
+static DEFINE_PER_CPU(riscv_timer_handler_t, riscv_timer_handler);
+
 static void riscv_clock_event_stop(void)
 {
 	if (static_branch_likely(&riscv_sstc_available)) {
@@ -140,11 +143,39 @@ void riscv_cs_get_mult_shift(u32 *mult, u32 *shift)
 }
 EXPORT_SYMBOL_GPL(riscv_cs_get_mult_shift);
 
+/**
+ * riscv_timer_set_interrupt_handler() - Set the supervisor timer interrupt handler
+ * @handler: function that handles the supervisor timer interrupt of this CPU,
+ *	     or NULL to use the clock event device of this driver
+ *
+ * Another driver can provide timer hardware that raises the supervisor timer
+ * interrupt. Call this function on the CPU with interrupts disabled. Set
+ * @handler when the clock event device of the other driver starts to use the
+ * interrupt, and set NULL when that device stops.
+ *
+ * Return: 0 on success, or -ENODEV if this driver has no timer interrupt.
+ */
+int riscv_timer_set_interrupt_handler(void (*handler)(void))
+{
+	if (!riscv_clock_event_irq)
+		return -ENODEV;
+
+	__this_cpu_write(riscv_timer_handler, handler);
+	return 0;
+}
+
 /* called directly from the low-level interrupt handler */
 static irqreturn_t riscv_timer_interrupt(int irq, void *dev_id)
 {
-	struct clock_event_device *evdev = this_cpu_ptr(&riscv_clock_event);
+	riscv_timer_handler_t handler = __this_cpu_read(riscv_timer_handler);
+	struct clock_event_device *evdev;
+
+	if (handler) {
+		handler();
+		return IRQ_HANDLED;
+	}
 
+	evdev = this_cpu_ptr(&riscv_clock_event);
 	riscv_clock_event_stop();
 	evdev->event_handler(evdev);
 
diff --git a/include/clocksource/timer-riscv.h b/include/clocksource/timer-riscv.h
index d7f455754e604f46abf006d40fc352cef952c4c5..c73e9d3e3b2c1903a320d18078c4c5c91e95c52b 100644
--- a/include/clocksource/timer-riscv.h
+++ b/include/clocksource/timer-riscv.h
@@ -12,5 +12,6 @@
 #include <linux/types.h>
 
 extern void riscv_cs_get_mult_shift(u32 *mult, u32 *shift);
+int riscv_timer_set_interrupt_handler(void (*handler)(void));
 
 #endif

-- 
2.47.3

