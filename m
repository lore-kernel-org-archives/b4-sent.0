From: Peter LaDow <pladow@gmail.com>
Date: Wed, 02 Dec 2026 15:17:47 -0800
Subject: [PATCH v2] leds: rgb: lp5860: Fix DOTONOFF register offsets
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261202-fix-lp5860-dotonoff-register-offset-calculation-v2-1-341a53c20e6a@gmail.com>
X-B4-Tracking: v=1; b=H4sIABqnEGsC/7WOTQ6CMBBGr0K6dkxbLT+uvIdxUcoATQolbW00h
 Ls7cAQTl+9L5r1ZWcRgMbJbsbKA2UbrZwJ5KpgZ9Twg2I6YSS5LISSH3r7BLaouOXQ++dn3PQQ
 cbEwYgCBiAqOdeTmdyAVtq1QppW6aSjGyLgFJcRQfT+KRLn34HA9ksa+/t7IAAWgEVnV9lZea3
 4dJW3c2fmJ7K8s/+rdt+wI7/Tc1TgEAAA==
To: Lee Jones <lee@kernel.org>, Pavel Machek <pavel@kernel.org>, 
 Griffin Kroah-Hartman <griffin@kroah.com>, 
 Steffen Trumtrar <s.trumtrar@pengutronix.de>
Cc: linux-leds@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Peter LaDow <pladow@gmail.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796253472; l=2632;
 i=pladow@gmail.com; s=20261120; h=from:subject:message-id;
 bh=dZ+dUNKTEMup1VDjKMDeqPZo++x0AN5wT4HaR6jFdTc=;
 b=xH354PWy7iVBsXHBejIa8kfvEq0mZkOp5XmU5IP+WiKcMhFK7q7g1KEb324vrOPTmou+jMl1l
 4glzA0OnKd3CO1K/bIvfVqHz99WvUoLvQVEb2ycwqN9ZtyjAZStAx3F
X-Developer-Key: i=pladow@gmail.com; a=ed25519;
 pk=GEdL9uXOAV0PnykeFpXX87oqKs0/Ac0qAUc4Oow7WN4=
X-Endpoint-Received: by B4 Relay for pladow@gmail.com/20261120 with auth_id=1585
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In the TI LP5860, the 18 current sinks for each scan line are spread
across three 8-bit registers (Dot_onoff0..2 for L0, Dot_onoff3..5 for
L1, and so on, with bits [7:2] reserved in the third register of each
line). The current driver assumes the dot enable bits are tightly
packed across consecutive registers without padding, resulting in
incorrect register offsets and bitmasks for lines after L0.

Calculate the target scan line first to determine the base register
offset for that line, then compute the sub-register offset and bitmask
for the current sink.

Closes: https://bugzilla.kernel.org/show_bug.cgi?id=222303
Fixes: f0a66563aa2d ("leds: Add support for TI LP5860 LED driver chip")
Signed-off-by: Peter LaDow <pladow@gmail.com>
---
Changes in v2:
- Remove the long ASCII register table and inline comments
- Wrap the register offset calculation to stay under 100 columns
- Include <linux/math.h> for DIV_ROUND_UP
- Add Closes: tag for Bugzilla #222303
- Link to v1: https://lore.kernel.org/r/20261120-fix-lp5860-dotonoff-register-offset-calculation-v1-1-ec1e78842380@gmail.com
---
 drivers/leds/rgb/leds-lp5860-core.c | 10 ++++++++--
 1 file changed, 8 insertions(+), 2 deletions(-)

diff --git a/drivers/leds/rgb/leds-lp5860-core.c b/drivers/leds/rgb/leds-lp5860-core.c
index e21d5f2302be..6310fb21894c 100644
--- a/drivers/leds/rgb/leds-lp5860-core.c
+++ b/drivers/leds/rgb/leds-lp5860-core.c
@@ -8,6 +8,7 @@
 #include <linux/led-class-multicolor.h>
 #include <linux/module.h>
 #include <linux/mutex.h>
+#include <linux/math.h>
 #include <linux/of_platform.h>
 #include <linux/property.h>
 #include <linux/regmap.h>
@@ -21,8 +22,13 @@ static struct lp5860_led *mcled_cdev_to_led(struct led_classdev_mc *mc_cdev)
 
 static int lp5860_set_dot_onoff(struct lp5860_led *led, unsigned int dot, bool enable)
 {
-	unsigned int offset = dot / LP5860_MAX_DOT_ONOFF_GROUP_NUM;
-	unsigned int mask = BIT(dot % LP5860_MAX_DOT_ONOFF_GROUP_NUM);
+	unsigned int line = dot / LP5860_MAX_LED_CONSTANT;
+	unsigned int channel = dot % LP5860_MAX_LED_CONSTANT;
+	unsigned int reg_per_line = DIV_ROUND_UP(LP5860_MAX_LED_CONSTANT,
+						 LP5860_MAX_DOT_ONOFF_GROUP_NUM);
+	unsigned int offset = line * reg_per_line +
+			      channel / LP5860_MAX_DOT_ONOFF_GROUP_NUM;
+	unsigned int mask = BIT(channel % LP5860_MAX_DOT_ONOFF_GROUP_NUM);
 
 	if (dot > LP5860_MAX_LED)
 		return -EINVAL;

---
base-commit: 5d3bdf40e316f47e7e3f8220b97bbec658852a96
change-id: 20261120-fix-lp5860-dotonoff-register-offset-calculation-bb55622a9975

Best regards,
-- 
Peter LaDow <pladow@gmail.com>

