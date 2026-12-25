From: Bin Luo <luob87709@gmail.com>
Subject: [PATCH] leds: trigger: pattern: Reject zero-duration step tuples
Date: Fri, 25 Dec 2026 19:46:51 +0800
To: Lee Jones <lee@kernel.org>, Pavel Machek <pavel@kernel.org>
Cc: Griffin Kroah-Hartman <griffin@kroah.com>, 
 Martin Kurbanov <mmkurbanov@salutedevices.com>, linux-leds@vger.kernel.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org
Message-Id: <20261225114651.400-1-luob87709@gmail.com>
X-Mailer: b4 0.16.0
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798199211; l=2439;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=wiljVTJ1JIJ+BokptO1YxVVNBDQx2ghhUtWAafYY/Y8=;
 b=uLNIhZu/rScHc5se5Z+V2op83S4+PU7kj0BeaGvrh8nzlH87qa/z8HCQ9a76e3KC7opsNxmRO
 98gLB7YF/GjDVHKgV0j0WA1A5fW8xcys4shZwey+ho0NKTgXTZOH2io
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When pattern_trig_timer_common_function() processes a step change
(curr->brightness == next->brightness), it restarts the timer with
curr->delta_t. Commit aa172ba73948 ("leds: trigger: pattern: Add support
for hrtimer") added PATTERN_TYPE_HR using a hardirq hrtimer that calls
hrtimer_forward_now(&data->hrtimer, ms_to_ktime(interval)) and returns
HRTIMER_RESTART.

Because pattern_trig_store_patterns_string() accepts delta_t == 0 for
every tuple, writing a zero-duration step pattern such as "0 0 0 0" to
hr_pattern causes hrtimer_forward_now() to clamp the 0 interval to
hrtimer_resolution (1 ns) and re-arm continuously in hardirq context,
locking up the CPU (e.g., triggering "clocksource: Watchdog remote CPU
read timed out").

Validate software patterns before starting the timer by walking the
reachable tuple sequence from index 0 and returning -EINVAL if any
reachable step-change tuple has delta_t == 0. Valid step-change pairs
like "0 100 0 0 255 100 255 0" (where the zero-duration second tuple is
skipped) and gradual dimming patterns like "0 100 255 0" remain accepted.

Fixes: aa172ba73948 ("leds: trigger: pattern: Add support for hrtimer")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
 drivers/leds/trigger/ledtrig-pattern.c | 27 +++++++++++++++++++++++++++
 1 file changed, 27 insertions(+)

--- a/drivers/leds/trigger/ledtrig-pattern.c
+++ b/drivers/leds/trigger/ledtrig-pattern.c
@@ -167,6 +167,30 @@
 	return HRTIMER_RESTART;
 }
 
+static int pattern_trig_validate_sw_pattern(struct pattern_trig_data *data)
+{
+	unsigned int i, curr = 0;
+
+	for (i = 0; i < data->npatterns; i++) {
+		unsigned int next = (curr + 1) % data->npatterns;
+
+		if (data->patterns[curr].brightness ==
+		    data->patterns[next].brightness) {
+			if (!data->patterns[curr].delta_t)
+				return -EINVAL;
+
+			if (!data->patterns[next].delta_t)
+				curr = (curr + 2) % data->npatterns;
+			else
+				curr = next;
+		} else {
+			curr = next;
+		}
+	}
+
+	return 0;
+}
+
 static int pattern_trig_start_pattern(struct led_classdev *led_cdev)
 {
 	struct pattern_trig_data *data = led_cdev->trigger_data;
@@ -183,6 +207,9 @@
 	if (data->npatterns < 2)
 		return -EINVAL;
 
+	if (pattern_trig_validate_sw_pattern(data))
+		return -EINVAL;
+
 	data->delta_t = 0;
 	data->curr = data->patterns;
 	data->next = data->patterns + 1;
-- 
2.43.0

