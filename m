From: Alexandre Hamamdjian <azkali.limited@gmail.com>
Date: Sat, 19 Dec 2026 13:04:37 +0700
Subject: [PATCH] hwmon: (pwm-fan) Turn the fan supply off on forced power
 off
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-pwm-fan-suspend-supply-v1-1-2ac258296dd5@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yXMwQrCMAwA0F8JOS/QVhisvyIe1jbVitbQWHWM/
 ftQj+/yVlRuhRU9rNj4VbQ8KnqwA2C8zPXMVBJ6QGfcaJ2dSN53ynMl7SpcE2kXuS00xZyNSSH
 E8YADoDTO5fOLj6e/tYcrx+d3w23bAfRXQoh6AAAA
X-Change-ID: 20261219-pwm-fan-suspend-supply-9cff00dbbc63
To: Guenter Roeck <linux@roeck-us.net>
Cc: Johannes Kirchmair <johannes.kirchmair@skidata.com>, 
 linux-hwmon@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Alexandre Hamamdjian <azkali.limited@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797660277; l=1101;
 i=azkali.limited@gmail.com; s=20261218; h=from:subject:message-id;
 bh=J+/0mmT+1VxD3Y9e5j0whKeLfa1pbV/i8GKOz2x2e4g=;
 b=gjdRBuTbiMym+W2m8kFDUfMWu8l3+wWBotFDSIkzH3aBSg2z3VLDabpjO4KluxMvxhDJ+Fumg
 0qTnDJdnGkwCb/nUee9BgyezhDnx3GNHHP/SNAX5Omt27UXCwR3WDH7
X-Developer-Key: i=azkali.limited@gmail.com; a=ed25519;
 pk=76CMjtryjo7+vXWLhDyPiyjTZndpMKhUlX2ATuW10t4=
X-Endpoint-Received: by B4 Relay for azkali.limited@gmail.com/20261218 with auth_id=1925
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A forced power off disables the PWM but leaves the regulator enabled.
Across suspend the fan then stays powered with no PWM. On boards where
a low PWM line means full speed, like the NVIDIA SHIELD Portable, it
runs flat out until resume.

Signed-off-by: Alexandre Hamamdjian <azkali.limited@gmail.com>
---
 drivers/hwmon/pwm-fan.c | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/drivers/hwmon/pwm-fan.c b/drivers/hwmon/pwm-fan.c
index f21150a56625..13bb9b51521d 100644
--- a/drivers/hwmon/pwm-fan.c
+++ b/drivers/hwmon/pwm-fan.c
@@ -184,8 +184,10 @@ static int pwm_fan_power_off(struct pwm_fan_ctx *ctx, bool force_disable)
 				    state,
 				    &enable_regulator);
 
-	if (force_disable)
+	if (force_disable) {
 		state->enabled = false;
+		enable_regulator = false;
+	}
 	state->duty_cycle = 0;
 	ret = pwm_apply_might_sleep(ctx->pwm, state);
 	if (ret) {

---
base-commit: 4ec6bc80cce1534fe02ad10f031a47952b7affa7
change-id: 20261219-pwm-fan-suspend-supply-9cff00dbbc63

Best regards,
--  
Alexandre Hamamdjian <azkali.limited@gmail.com>

