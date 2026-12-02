From: Matt Moeller <matthew.moeller@kinze.com>
Date: Wed, 02 Dec 2026 11:34:55 -0600
Subject: [PATCH 2/2] leds: rgb: leds-group-multicolor: Fix overflow with
 high max_brightness
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261202-for-upstream-v1-2-709b6da8706b@kinze.com>
References: <20261202-for-upstream-v1-0-709b6da8706b@kinze.com>
In-Reply-To: <20261202-for-upstream-v1-0-709b6da8706b@kinze.com>
To: Lee Jones <lee@kernel.org>, Pavel Machek <pavel@kernel.org>, 
 Griffin Kroah-Hartman <griffin@kroah.com>, Daniel Mack <daniel@zonque.org>, 
 Jean-Jacques Hiblot <jjhiblot@traphandler.com>
Cc: linux-leds@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Matt Moeller <matthew.moeller@kinze.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796232915; l=2026;
 i=matthew.moeller@kinze.com; s=20261202; h=from:subject:message-id;
 bh=SJXehIpsqV+iQImVStely5zJkNszRiMYk2I6KSEgdu4=;
 b=sCQjulfJt89AINsFIcBqcKRKmORmNZDylq76Zmvu/2bf7jj69MYiAbFW/9Sqo4A+9pMGdSYSo
 dgdsbQkUgiYDhsEf9xdJa+jXHUpzZWUvFT++IMMeLIGmQDaa9ocF+GK
X-Developer-Key: i=matthew.moeller@kinze.com; a=ed25519;
 pk=JySOK4I4nq7IdjCTDrJ2bfdeioLfzUkXqkJX1bcv9Hc=
X-Endpoint-Received: by B4 Relay for matthew.moeller@kinze.com/20261202 with auth_id=1722
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

leds_gmc_set() multiplies brightness, intensity and the monochromatic
LED's max_brightness in unsigned int, and DIV_ROUND_CLOSEST() then adds
half the divisor. With 12-bit LEDs (max_brightness 4095, e.g. the
IS31FL3293) the result passes UINT_MAX as soon as brightness *
intensity passes about 2^20, and the LEDs get wrapped values: a group at
4095 with intensities 1605 1284 0 sets red 68 and green 3 instead of
1605 and 1284, and a group brightness of 256 at full intensity sets 0.

Do the calculation in 64 bits.

The problem was found and this fix written with help from Claude
(Anthropic), and tested on hardware.

Fixes: 37d0849ed392 ("leds: rgb: Add a multicolor LED driver to group monochromatic LEDs")
Cc: stable@vger.kernel.org
Signed-off-by: Matt Moeller <matthew.moeller@kinze.com>
---
 drivers/leds/rgb/leds-group-multicolor.c | 7 +++++--
 1 file changed, 5 insertions(+), 2 deletions(-)

diff --git a/drivers/leds/rgb/leds-group-multicolor.c b/drivers/leds/rgb/leds-group-multicolor.c
index a707d51c6a4b..797538f73115 100644
--- a/drivers/leds/rgb/leds-group-multicolor.c
+++ b/drivers/leds/rgb/leds-group-multicolor.c
@@ -15,6 +15,7 @@
 #include <linux/leds.h>
 #include <linux/led-class-multicolor.h>
 #include <linux/math.h>
+#include <linux/math64.h>
 #include <linux/module.h>
 #include <linux/platform_device.h>
 #include <linux/property.h>
@@ -41,8 +42,10 @@ static int leds_gmc_set(struct led_classdev *cdev, enum led_brightness brightnes
 		 * Scale the brightness according to relative intensity of the
 		 * color AND the max brightness of the monochromatic LED.
 		 */
-		mono_brightness = DIV_ROUND_CLOSEST(brightness * intensity * mono_max_brightness,
-						    group_max_brightness * group_max_brightness);
+		mono_brightness = DIV64_U64_ROUND_CLOSEST((u64)brightness * intensity *
+							  mono_max_brightness,
+							  (u64)group_max_brightness *
+							  group_max_brightness);
 
 		led_set_brightness(mono, mono_brightness);
 	}

-- 
2.53.0

