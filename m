From: Mikhail Nezhinsky <mikhail.nezhinsky@gmail.com>
Date: Sat, 02 Jan 2027 05:34:09 +0100
Subject: [PATCH v2 2/2] hwmon: (ntc_thermistor) Fix the ncpXXwm474 sensor
 table
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-ntc-wm474-v2-2-cafc57b2c2c5@gmail.com>
References: <20270102-ntc-wm474-v2-0-cafc57b2c2c5@gmail.com>
In-Reply-To: <20270102-ntc-wm474-v2-0-cafc57b2c2c5@gmail.com>
To: Guenter Roeck <linux@roeck-us.net>, 
 Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Sebastian Reichel <sre@kernel.org>
Cc: Linus Walleij <linusw@kernel.org>, 
 Emil Dahl Juhl <juhl.emildahl@gmail.com>, 
 Sascha Hauer <s.hauer@pengutronix.de>, linux-hwmon@vger.kernel.org, 
 linux-pm@vger.kernel.org, linux-input@vger.kernel.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Mikhail Nezhinsky <mikhail.nezhinsky@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798864448; l=4624;
 i=mikhail.nezhinsky@gmail.com; s=20261230; h=from:subject:message-id;
 bh=X8mQ28+138QPhya+643Z+aG6iDdraJwZVuoO/opZzZI=;
 b=ctBX4uJ35INw4smXhHHHwMkq1Y7XsRU1SWqGpRmW5CC8bxkzkemQ0yL0uCBLgr02JrXn5O8m4
 o8PeZD2wgSBAZ6WJ87rTwZfqUWZfnRIj6mB8j5dEd+JC2Ja4nIr0i0q
X-Developer-Key: i=mikhail.nezhinsky@gmail.com; a=ed25519;
 pk=GPXxywd0/I6QsnzylsA6w4lYLXfW18h5IFahcmpO55w=
X-Endpoint-Received: by B4 Relay for mikhail.nezhinsky@gmail.com/20261230 with auth_id=2051
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The table for the Murata NCP18WM474 was read off a graph at a few points,
with straight lines between them. The resistance of a thermistor falls
roughly exponentially with temperature, so most values between those
points are too high, and the entries at -20 degrees C and below are too
low. As a result a true -15 degrees C is reported as -12.4, 10 as 15.3
and 35 as 38.7. The error grows to 11 degrees near -28.6, and below that
there is no reading at all, because the first entry of the table is too
small.

Use the nominal resistances that Murata publishes for this part. They
give B-constants of 4500 K (25/50), 4571 K (25/80), 4582 K (25/85) and
4614 K (25/100), the same as on Murata's product page.

Below 5 degrees C the new entries are more than 429 kOhm apart, so this
change needs "fixp-arith: Fix overflow in fixp_linear_interpolate()".

Link: https://pim.murata.com/asset/pim4/ntcForTemperatureSensor/NTHCG204_TXT_NTCFORTEMPERATURESENSOR
Link: https://www.murata.com/en-eu/products/productdetail?partno=NCP18WM474E03RB
Fixes: 13e6612fd333 ("hwmon: (ntc-thermistor) Add Murata ncp18wm474")
Cc: stable@vger.kernel.org
Signed-off-by: Mikhail Nezhinsky <mikhail.nezhinsky@gmail.com>
---
AI agents found the problem and prepared the table and this text.
I have read both changes and take responsibility for them.
Only the numbers in the table change. The temperatures above were
computed with the driver's own functions, after the previous change.
With the new table they are exact at the entries and within 0.3 degrees
between them, compared with Murata's values in steps of 1 degree. The
driver was compiled for x86_64 and 32-bit arm. Not tested on hardware.
---
 drivers/hwmon/ntc_thermistor.c | 66 +++++++++++++++++++++---------------------
 1 file changed, 33 insertions(+), 33 deletions(-)

diff --git a/drivers/hwmon/ntc_thermistor.c b/drivers/hwmon/ntc_thermistor.c
index 3ed5048..204a123 100644
--- a/drivers/hwmon/ntc_thermistor.c
+++ b/drivers/hwmon/ntc_thermistor.c
@@ -220,40 +220,40 @@ static const struct ntc_compensation ncpXXxh103[] = {
 };
 
 static const struct ntc_compensation ncpXXwm474[] = {
-	{ .temp_c	= -40, .ohm	= 10900000 },
-	{ .temp_c	= -35, .ohm	= 9600000 },
-	{ .temp_c	= -30, .ohm	= 8300000 },
-	{ .temp_c	= -25, .ohm	= 7000000 },
-	{ .temp_c	= -20, .ohm	= 5980000 },
-	{ .temp_c	= -15, .ohm	= 4960000 },
-	{ .temp_c	= -10, .ohm	= 3940000 },
-	{ .temp_c	= -5, .ohm	= 2920000 },
-	{ .temp_c	= 0, .ohm	= 1900000 },
-	{ .temp_c	= 5, .ohm	= 1614000 },
-	{ .temp_c	= 10, .ohm	= 1328000 },
-	{ .temp_c	= 15, .ohm	= 1042000 },
-	{ .temp_c	= 20, .ohm	= 756000 },
+	{ .temp_c	= -40, .ohm	= 24751661 },
+	{ .temp_c	= -35, .ohm	= 17127169 },
+	{ .temp_c	= -30, .ohm	= 12014762 },
+	{ .temp_c	= -25, .ohm	= 8524305 },
+	{ .temp_c	= -20, .ohm	= 6113811 },
+	{ .temp_c	= -15, .ohm	= 4435437 },
+	{ .temp_c	= -10, .ohm	= 3249216 },
+	{ .temp_c	= -5, .ohm	= 2403515 },
+	{ .temp_c	= 0, .ohm	= 1794358 },
+	{ .temp_c	= 5, .ohm	= 1351294 },
+	{ .temp_c	= 10, .ohm	= 1025870 },
+	{ .temp_c	= 15, .ohm	= 785018 },
+	{ .temp_c	= 20, .ohm	= 605252 },
 	{ .temp_c	= 25, .ohm	= 470000 },
-	{ .temp_c	= 30, .ohm	= 404000 },
-	{ .temp_c	= 35, .ohm	= 338000 },
-	{ .temp_c	= 40, .ohm	= 272000 },
-	{ .temp_c	= 45, .ohm	= 206000 },
-	{ .temp_c	= 50, .ohm	= 140000 },
-	{ .temp_c	= 55, .ohm	= 122000 },
-	{ .temp_c	= 60, .ohm	= 104000 },
-	{ .temp_c	= 65, .ohm	= 86000 },
-	{ .temp_c	= 70, .ohm	= 68000 },
-	{ .temp_c	= 75, .ohm	= 50000 },
-	{ .temp_c	= 80, .ohm	= 44200 },
-	{ .temp_c	= 85, .ohm	= 38400 },
-	{ .temp_c	= 90, .ohm	= 32600 },
-	{ .temp_c	= 95, .ohm	= 26800 },
-	{ .temp_c	= 100, .ohm	= 21000 },
-	{ .temp_c	= 105, .ohm	= 18600 },
-	{ .temp_c	= 110, .ohm	= 16200 },
-	{ .temp_c	= 115, .ohm	= 13800 },
-	{ .temp_c	= 120, .ohm	= 11400 },
-	{ .temp_c	= 125, .ohm	= 9000 },
+	{ .temp_c	= 30, .ohm	= 367480 },
+	{ .temp_c	= 35, .ohm	= 289186 },
+	{ .temp_c	= 40, .ohm	= 229014 },
+	{ .temp_c	= 45, .ohm	= 182485 },
+	{ .temp_c	= 50, .ohm	= 146215 },
+	{ .temp_c	= 55, .ohm	= 117828 },
+	{ .temp_c	= 60, .ohm	= 95420 },
+	{ .temp_c	= 65, .ohm	= 77718 },
+	{ .temp_c	= 70, .ohm	= 63584 },
+	{ .temp_c	= 75, .ohm	= 52260 },
+	{ .temp_c	= 80, .ohm	= 43166 },
+	{ .temp_c	= 85, .ohm	= 35808 },
+	{ .temp_c	= 90, .ohm	= 29828 },
+	{ .temp_c	= 95, .ohm	= 24961 },
+	{ .temp_c	= 100, .ohm	= 20955 },
+	{ .temp_c	= 105, .ohm	= 17668 },
+	{ .temp_c	= 110, .ohm	= 14951 },
+	{ .temp_c	= 115, .ohm	= 12695 },
+	{ .temp_c	= 120, .ohm	= 10824 },
+	{ .temp_c	= 125, .ohm	= 9259 },
 };
 
 /*

-- 
2.56.0

