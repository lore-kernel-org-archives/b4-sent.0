From: Rudraksha Gupta <guptarud@gmail.com>
Date: Fri, 11 Dec 2026 19:35:13 -0800
Subject: [PATCH 07/10] input: button_kbd: Debounce button events
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-ppp-v1-7-5752d3cc0ed1@gmail.com>
References: <20261211-ppp-v1-0-5752d3cc0ed1@gmail.com>
In-Reply-To: <20261211-ppp-v1-0-5752d3cc0ed1@gmail.com>
To: u-boot@lists.u-boot-project.org
Cc: Lukasz Majewski <lukma@nabladev.com>, Quentin Schulz <u-boot@0leil.net>, 
 Tom Rini <trini@konsulko.com>, Anatolij Gustschin <ag.dev.uboot@gmail.com>, 
 Johan Jonker <jbx6244@gmail.com>, 
 Alper Nebi Yasak <alpernebiyasak@gmail.com>, 
 =?utf-8?q?J=C3=A9r=C3=A9mie_Dautheribes_=28Schneider_Electric=29?= <jeremie.dautheribes@bootlin.com>, 
 Marek Vasut <marex@nabladev.com>, 
 Ilias Apalodimas <ilias.apalodimas@linaro.org>, 
 Peter Robinson <pbrobinson@gmail.com>, Rudraksha Gupta <guptarud@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797046507; l=2680;
 i=guptarud@gmail.com; s=20240916; h=from:subject:message-id;
 bh=9xvt3inqK/J3tuHe1Kd8/Xy8M33ab/6uGnx1HGMzVS4=;
 b=EYYScdj6K8eq3CPehc6NmjyvKOAfXoFBeoCXN9fiRl75jIPhsktrzScZYko6s52uOV6Uu4mgA
 h/iwq0AJftQDkmy9Zjxhn6ECmncLmvBb4QjJxdnl8BxWkBe4+3q96SS
X-Developer-Key: i=guptarud@gmail.com; a=ed25519;
 pk=ETrudRugWAtOpr0OhRiheQ1lXM4Kk4KGFnBySlKDi2I=
X-Endpoint-Received: by B4 Relay for guptarud@gmail.com/20240916 with auth_id=211
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

button_kbd reads each button once per poll and reports every change.
Switch bounce and the slow voltage ramp of adc-keys buttons therefore
turn one press into several key events: in bootmenu, one press moves
the cursor by several entries.

Scan the buttons at most every 20 ms and only report a new state once
two scans in a row agree.

Signed-off-by: Rudraksha Gupta <guptarud@gmail.com>
---
 drivers/input/button_kbd.c | 18 +++++++++++++++++-
 1 file changed, 17 insertions(+), 1 deletion(-)

diff --git a/drivers/input/button_kbd.c b/drivers/input/button_kbd.c
index 0a917ac8b99..498dcd41472 100644
--- a/drivers/input/button_kbd.c
+++ b/drivers/input/button_kbd.c
@@ -11,22 +11,30 @@
 #include <button.h>
 #include <dm/device-internal.h>
 #include <log.h>
+#include <time.h>
 #include <asm/io.h>
 #include <asm/gpio.h>
 #include <linux/delay.h>
 #include <linux/input.h>
 
+/* Longer than typical switch bounce, so it settles between two scans */
+#define BUTTON_SCAN_INTERVAL_MS	20
+
 /**
  * struct button_kbd_priv - driver private data
  *
  * @input: input configuration
  * @button_size: number of buttons found
  * @old_state: a pointer to old button states array. Used to determine button state change.
+ * @last_state: button states seen by the previous scan, used for debouncing
+ * @last_scan: time of the previous scan, in milliseconds
  */
 struct button_kbd_priv {
 	struct input_config *input;
 	u32 button_size;
 	u32 *old_state;
+	u32 *last_state;
+	ulong last_scan;
 };
 
 static int button_kbd_start(struct udevice *dev)
@@ -63,6 +71,7 @@ static int button_kbd_start(struct udevice *dev)
 
 	priv->button_size = i;
 	priv->old_state = calloc(i, sizeof(int));
+	priv->last_state = calloc(i, sizeof(int));
 
 	return 0;
 }
@@ -75,6 +84,10 @@ int button_read_keys(struct input_config *input)
 	int i = 0;
 	u32 code, state, state_changed = 0;
 
+	if (get_timer(priv->last_scan) < BUTTON_SCAN_INTERVAL_MS)
+		return 0;
+	priv->last_scan = get_timer(0);
+
 	uclass_id_foreach_dev(UCLASS_BUTTON, button_gpio_devp, uc) {
 		struct button_uc_plat *uc_plat = dev_get_uclass_plat(button_gpio_devp);
 		/* Ignore the top-level button node */
@@ -85,7 +98,10 @@ int button_read_keys(struct input_config *input)
 			continue;
 
 		state = button_get_state(button_gpio_devp);
-		state_changed = state != priv->old_state[i];
+		/* Only accept a new state once two consecutive scans agree */
+		state_changed = state == priv->last_state[i] &&
+				state != priv->old_state[i];
+		priv->last_state[i] = state;
 
 		if (state_changed) {
 			debug("%s: %d\n", uc_plat->label, code);

-- 
2.56.1

