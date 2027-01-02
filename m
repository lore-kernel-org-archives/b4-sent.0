From: Joseph Morse <still_@mailum.com>
Date: Sat, 02 Jan 2027 01:10:43 -0500
Subject: [PATCH] hwmon: (sch56xx) use guard(mutex) and scoped_guard() for
 locking
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-hwmon-sch56xx-guard-v1-1-384bf51f412c@mailum.com>
X-B4-Tracking: v=1; b=H4sIAOKUOGsC/x3MPQqAMAxA4atIZgNpxd+riEOp0WawSotaEO9uc
 fyG9x6IHIQjDMUDgS+JsvsMVRZgnfEro8zZoEm3pEiju7fdY7SublLC9TRhRmM7TbVVxFUPuTw
 CL5L+6zi97wesKanhZQAAAA==
X-Change-ID: 20270102-hwmon-sch56xx-guard-ac8205c10e39
To: Guenter Roeck <linux@roeck-us.net>
Cc: linux-hwmon@vger.kernel.org, Joseph Morse <still_@mailum.com>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798870276; l=4323;
 i=still_@mailum.com; h=from:subject:message-id;
 bh=7s5u4y6Yf5Glar9wF70dMveeRMMI3rCleKe1QK7OqWE=;
 b=uG4vuFB9eady8f9NNG2pMPsd/hU29kUMnVCliDexcQ6U7PbLJhbfUyrjP8KlhJh7KquGHll3g
 JuzpK+7PQzQCiE0VNwLj3fcS1ryrS4pTh/0O5LkjKgnPk5pZrP/ga2d
X-Developer-Key: i=still_@mailum.com; a=ed25519;
 pk=d7bcGc+qnTDxWd1aJoR3V3NFdLQI+2CPCFcfY0+641o=
X-Endpoint-Received: by B4 Relay for still_@mailum.com/default with auth_id=2077
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Let guard(mutex) and scoped_guard() handle unlocking the bus and
watchdog mutexes automatically instead of spelling out mutex_unlock()
on every exit path.

Signed-off-by: Joseph Morse <still_@mailum.com>
---
 drivers/hwmon/sch56xx-common.c | 36 ++++++++++++++----------------------
 1 file changed, 14 insertions(+), 22 deletions(-)

diff --git a/drivers/hwmon/sch56xx-common.c b/drivers/hwmon/sch56xx-common.c
index 3ca9e6c6149ae9c0c17f5164b99c527fb45032b2..1206c152d24f04c2c150422fa554a17be5f5ed30 100644
--- a/drivers/hwmon/sch56xx-common.c
+++ b/drivers/hwmon/sch56xx-common.c
@@ -6,6 +6,7 @@
 
 #define pr_fmt(fmt) KBUILD_MODNAME ": " fmt
 
+#include <linux/cleanup.h>
 #include <linux/module.h>
 #include <linux/init.h>
 #include <linux/platform_device.h>
@@ -285,9 +286,8 @@ static int sch56xx_reg_write(void *context, unsigned int reg, unsigned int val)
 	struct sch56xx_bus_context *bus = context;
 	int ret;
 
-	mutex_lock(bus->lock);
+	guard(mutex)(bus->lock);
 	ret = sch56xx_write_virtual_reg(bus->addr, (u16)reg, (u8)val);
-	mutex_unlock(bus->lock);
 
 	return ret;
 }
@@ -297,9 +297,8 @@ static int sch56xx_reg_read(void *context, unsigned int reg, unsigned int *val)
 	struct sch56xx_bus_context *bus = context;
 	int ret;
 
-	mutex_lock(bus->lock);
+	guard(mutex)(bus->lock);
 	ret = sch56xx_read_virtual_reg(bus->addr, (u16)reg);
-	mutex_unlock(bus->lock);
 
 	if (ret < 0)
 		return ret;
@@ -373,11 +372,10 @@ static int watchdog_set_timeout(struct watchdog_device *wddev,
 		control = data->watchdog_control & ~SCH56XX_WDOG_TIME_BASE_SEC;
 
 	if (data->watchdog_control != control) {
-		mutex_lock(data->io_lock);
+		guard(mutex)(data->io_lock);
 		ret = sch56xx_write_virtual_reg(data->addr,
 						SCH56XX_REG_WDOG_CONTROL,
 						control);
-		mutex_unlock(data->io_lock);
 		if (ret)
 			return ret;
 
@@ -419,20 +417,20 @@ static int watchdog_start(struct watchdog_device *wddev)
 	 * first!
 	 */
 
-	mutex_lock(data->io_lock);
+	guard(mutex)(data->io_lock);
 
 	/* 1. Reset the watchdog countdown counter */
 	ret = sch56xx_write_virtual_reg(data->addr, SCH56XX_REG_WDOG_PRESET,
 					data->watchdog_preset);
 	if (ret)
-		goto leave;
+		return ret;
 
 	/* 2. Enable output */
 	val = data->watchdog_output_enable | SCH56XX_WDOG_OUTPUT_ENABLE;
 	ret = sch56xx_write_virtual_reg(data->addr,
 					SCH56XX_REG_WDOG_OUTPUT_ENABLE, val);
 	if (ret)
-		goto leave;
+		return ret;
 
 	data->watchdog_output_enable = val;
 
@@ -441,9 +439,7 @@ static int watchdog_start(struct watchdog_device *wddev)
 	if (val & 0x01)
 		outb(0x01, data->addr + 9);
 
-leave:
-	mutex_unlock(data->io_lock);
-	return ret;
+	return 0;
 }
 
 static int watchdog_trigger(struct watchdog_device *wddev)
@@ -452,10 +448,9 @@ static int watchdog_trigger(struct watchdog_device *wddev)
 	int ret;
 
 	/* Reset the watchdog countdown counter */
-	mutex_lock(data->io_lock);
+	guard(mutex)(data->io_lock);
 	ret = sch56xx_write_virtual_reg(data->addr, SCH56XX_REG_WDOG_PRESET,
 					data->watchdog_preset);
-	mutex_unlock(data->io_lock);
 
 	return ret;
 }
@@ -467,10 +462,9 @@ static int watchdog_stop(struct watchdog_device *wddev)
 	u8 val;
 
 	val = data->watchdog_output_enable & ~SCH56XX_WDOG_OUTPUT_ENABLE;
-	mutex_lock(data->io_lock);
+	guard(mutex)(data->io_lock);
 	ret = sch56xx_write_virtual_reg(data->addr,
 					SCH56XX_REG_WDOG_OUTPUT_ENABLE, val);
-	mutex_unlock(data->io_lock);
 	if (ret)
 		return ret;
 
@@ -493,12 +487,10 @@ void sch56xx_watchdog_register(struct device *parent, u16 addr, u32 revision,
 	int err, control, output_enable;
 
 	/* Cache the watchdog registers */
-	mutex_lock(io_lock);
-	control =
-		sch56xx_read_virtual_reg(addr, SCH56XX_REG_WDOG_CONTROL);
-	output_enable =
-		sch56xx_read_virtual_reg(addr, SCH56XX_REG_WDOG_OUTPUT_ENABLE);
-	mutex_unlock(io_lock);
+	scoped_guard(mutex, io_lock) {
+		control = sch56xx_read_virtual_reg(addr, SCH56XX_REG_WDOG_CONTROL);
+		output_enable = sch56xx_read_virtual_reg(addr, SCH56XX_REG_WDOG_OUTPUT_ENABLE);
+	}
 
 	if (control < 0)
 		return;

---
base-commit: 7fb701e686ca2395cb196a473617499557d0e56c
change-id: 20270102-hwmon-sch56xx-guard-ac8205c10e39

Abra cadabra,
-- 
Joseph Morse <still_@mailum.com>

