From: Mikhail Nezhinsky <mikhail.nezhinsky@gmail.com>
Date: Sat, 02 Jan 2027 05:34:08 +0100
Subject: [PATCH v2 1/2] fixp-arith: Fix overflow in
 fixp_linear_interpolate()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-ntc-wm474-v2-1-cafc57b2c2c5@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798864448; l=2385;
 i=mikhail.nezhinsky@gmail.com; s=20261230; h=from:subject:message-id;
 bh=HCnZoJnogddiJO2o0JwpekvrPLFNDZG5rJTma1RNsE4=;
 b=WV15x/kD2Koi2/A/Y25LA0Eu9AX6GSGUwM/npFwLuZcCFiqr7n0Z9vQRxccI1hGWth3BHc+Td
 36GbUB6dLPlBKaFzhY/vJnrmo7OI+wCPqoyJr3S9MuGXjIGHH1R44HP
X-Developer-Key: i=mikhail.nezhinsky@gmail.com; a=ed25519;
 pk=GPXxywd0/I6QsnzylsA6w4lYLXfW18h5IFahcmpO55w=
X-Endpoint-Received: by B4 Relay for mikhail.nezhinsky@gmail.com/20261230 with auth_id=2051
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

fixp_linear_interpolate() multiplies the two differences in 32 bits.
Two callers have tables with larger products, so they get a wrong value
between some neighbouring entries:

- ntc_thermistor multiplies millidegrees by ohms. With entries 5 degrees
  apart this overflows when they differ by more than 429 kOhm. That
  happens with ncpXXwb473, ncpXXwl333, ncpXXwf104 and ncpXXwm474 in
  parts of the range below -4 degrees C, depending on the sensor. The
  temperature is then wrong by up to 10 degrees. For example, an
  NCP03WF104 at -29 degrees C is reported as -21.9.

- power_supply_vbat2ri() multiplies microvolts by microohms. All
  voltage-to-resistance tables in samsung-sdi-battery.c overflow in a
  part of their voltage range. For example, eb585157lu at 3.43 V while
  discharging gives 388 mOhm instead of 203. ab8500_fg uses this
  resistance to estimate the charge.

Do the multiplication in 64 bits. Values that did not overflow stay the
same.

In ntc_thermistor the same product was open-coded before it moved to
this helper in commit bd56c1e9603a ("hwmon: (ntc_thermistor) Use
library interpolation").

Fixes: 8d502ef682fd ("fixp-arith: add a linear interpolation function")
Fixes: c8aee3f41cb8 ("power: supply: Static data for Samsung batteries")
Cc: stable@vger.kernel.org
Reviewed-by: Linus Walleij <linusw@kernel.org>
Signed-off-by: Mikhail Nezhinsky <mikhail.nezhinsky@gmail.com>
---
AI agents found the problem and prepared the change and this text.
I have read both changes and take responsibility for them.
The old and the new function were run outside the kernel with the tables
of both drivers. ntc_thermistor and power_supply_core were compiled for
x86_64 and 32-bit arm. Not tested on hardware.
---
 include/linux/fixp-arith.h | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/include/linux/fixp-arith.h b/include/linux/fixp-arith.h
index b9fb53f..b652a00 100644
--- a/include/linux/fixp-arith.h
+++ b/include/linux/fixp-arith.h
@@ -162,7 +162,8 @@ static inline int fixp_linear_interpolate(int x0, int y0, int x1, int y1, int x)
 	if (x1 == x0 || x == x1)
 		return y1;
 
-	return y0 + ((y1 - y0) * (x - x0) / (x1 - x0));
+	/* The product of the two differences may not fit in 32 bits */
+	return y0 + (int)div_s64((s64)(y1 - y0) * (x - x0), x1 - x0);
 }
 
 #endif

-- 
2.56.0

