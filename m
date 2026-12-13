From: Sourajyoti Basak <wiz28@protonmail.com>
Date: Sun, 13 Dec 2026 23:20:25 +0530
Subject: [PATCH 2/2] platform/x86: ideapad-laptop: Add battery manufacture
 date
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-ideapad-battery-temp-v1-2-af629d1e50ba@protonmail.com>
References: <20261213-ideapad-battery-temp-v1-0-af629d1e50ba@protonmail.com>
In-Reply-To: <20261213-ideapad-battery-temp-v1-0-af629d1e50ba@protonmail.com>
To: Mark Pearson <mpearson-lenovo@squebb.ca>, 
 "Derek J. Clark" <derekjohn.clark@gmail.com>, Rong Zhang <i@rong.moe>, 
 Ike Panhc <ikepanhc@gmail.com>, Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>
Cc: platform-driver-x86@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Sourajyoti Basak <wiz28@protonmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=3401; i=wiz28@protonmail.com;
 h=from:subject:message-id; bh=vnOnQFmyaUeUx6KEjXDVevtC2ffXzxshmqz5SI4v5cw=;
 b=owEBbQKS/ZANAwAKAVFIHiywO/RaAcsmYgBrHtrkrKLbrY/z20Bdx1JxLOtJbYnRWZ+JFVKC/
 mSa4/e0lK+JAjMEAAEKAB0WIQQgHAwNVCJBw6uKChlRSB4ssDv0WgUCax7a5AAKCRBRSB4ssDv0
 Wr5JEACL2+RdWKLIB1m+oXnRhTy9ylz8dBiLQa3BbLuNx7k8AuxGzFMciY9I4WmknvnCtAOBKee
 +d6/ysSTylNU/fthbSSsdt57atpnAjYKFiy7R5NTPm1hUQJzqxyhPNIuGmWSqMZ7Et6/ufeTQst
 S64XNytCIg3SZmGNKALEex63oZMa+QfIF2kQaeuwHesYHjU0I/DVQjN+Vo16dtm1qfQUH6+5IrR
 JkTVUTzkyxVdx/yeZWFeqICNYnyHy7kwzbzEBFyHuLkljYhad3ZRIRufwvNr3PEymNMBdGGr+Q/
 o2tOS0hoBqQeSSh1aV5EtvDQv9aGLQoyKQt8zaS1Y4rKXWecIIA38Qrah7sXHb1iEwd0pPPCuLR
 B7JIZY6ljFVqosXsFP7kYhGdJnxOO/7TkfVuNs0F9C9R++r1znChbP5pcsJT4Och53esVJGS9wa
 XxkyHZ8OzbRRcbGP3ZycZM5oRV/rq1zferxL2aDW8oHf564QoUT8Z+Ajl/42wO5gjlHgGFMjeyN
 krmkNS27xUpYqXAKblOdU1QHhL9//ich9160JMvb401GMdkeViOxgZ9f7LLL9jJ9xW009xyAriR
 7DdrHhBsApQ4sXyIZIhRmW54w4hd9Apmtae6HmHMCGkty3adFnk3+m5B6w2CDzYJkA0OqqAag9Z
 y3odKMzjGZPdF3A==
X-Developer-Key: i=wiz28@protonmail.com; a=openpgp;
 fpr=201C0C0D542241C3AB8A0A1951481E2CB03BF45A
X-Endpoint-Received: by B4 Relay for wiz28@protonmail.com/default with auth_id=1862
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The GSBI buffer also holds the date the battery was manufactured. Expose
it through the manufacture_year, manufacture_month and manufacture_day
power supply properties.

The date is packed into one 16-bit word: the day in bits 4-0, the month
in bits 8-5 and the years since 1980 in bits 15-9. The firmware of the
machine below decodes it the same way in its WQAD method. Return -ENODATA
if the word does not hold a plausible date.

Tested on a Lenovo IdeaPad 3 15ALC6 (82KU) running the pdx86 for-next
branch: the battery reported 2021-12-13, and the module could be removed
and loaded again without warnings.

An AI assistant (Claude) helped write and review this code. I reviewed
it and tested it on the hardware.

Signed-off-by: Sourajyoti Basak <wiz28@protonmail.com>
---
 drivers/platform/x86/lenovo/ideapad-laptop.c | 34 ++++++++++++++++++++++++++++
 1 file changed, 34 insertions(+)

diff --git a/drivers/platform/x86/lenovo/ideapad-laptop.c b/drivers/platform/x86/lenovo/ideapad-laptop.c
index 99e74fded..0f6ea4c1f 100644
--- a/drivers/platform/x86/lenovo/ideapad-laptop.c
+++ b/drivers/platform/x86/lenovo/ideapad-laptop.c
@@ -12,6 +12,7 @@
 #include <linux/backlight.h>
 #include <linux/bitfield.h>
 #include <linux/bitops.h>
+#include <linux/bits.h>
 #include <linux/bug.h>
 #include <linux/cleanup.h>
 #include <linux/compiler.h>
@@ -57,6 +58,12 @@
 /* Offset of the temperature word in the GSBI buffer */
 #define IDEAPAD_GSBI_TEMP_OFFSET 0x0e
 
+/* Manufacture date word in the GSBI buffer: day, month, year since 1980 */
+#define IDEAPAD_GSBI_DATE_OFFSET 0x10
+#define IDEAPAD_GSBI_DATE_YEAR GENMASK(15, 9)
+#define IDEAPAD_GSBI_DATE_MONTH GENMASK(8, 5)
+#define IDEAPAD_GSBI_DATE_DAY GENMASK(4, 0)
+
 enum {
 	CFG_CAP_BT_BIT       = 16,
 	CFG_CAP_3G_BIT       = 17,
@@ -2660,6 +2667,9 @@ static int ideapad_battery_check(struct ideapad_private *priv)
 
 static const enum power_supply_property ideapad_power_supply_gsbi_props[] = {
 	POWER_SUPPLY_PROP_TEMP,
+	POWER_SUPPLY_PROP_MANUFACTURE_YEAR,
+	POWER_SUPPLY_PROP_MANUFACTURE_MONTH,
+	POWER_SUPPLY_PROP_MANUFACTURE_DAY,
 };
 
 static int ideapad_gsbi_get_property(struct power_supply *psy,
@@ -2669,6 +2679,7 @@ static int ideapad_gsbi_get_property(struct power_supply *psy,
 				     union power_supply_propval *val)
 {
 	struct ideapad_private *priv = ext_data;
+	unsigned int year, month, day;
 	u16 word;
 	int err;
 
@@ -2682,6 +2693,29 @@ static int ideapad_gsbi_get_property(struct power_supply *psy,
 		/* Deci-kelvin with a 273 offset to deci-degrees Celsius */
 		val->intval = word - 2730;
 		return 0;
+
+	case POWER_SUPPLY_PROP_MANUFACTURE_YEAR:
+	case POWER_SUPPLY_PROP_MANUFACTURE_MONTH:
+	case POWER_SUPPLY_PROP_MANUFACTURE_DAY:
+		err = eval_gsbi_word(priv->adev->handle,
+				     IDEAPAD_GSBI_DATE_OFFSET, &word);
+		if (err)
+			return err;
+
+		year = FIELD_GET(IDEAPAD_GSBI_DATE_YEAR, word) + 1980;
+		month = FIELD_GET(IDEAPAD_GSBI_DATE_MONTH, word);
+		day = FIELD_GET(IDEAPAD_GSBI_DATE_DAY, word);
+
+		if (month < 1 || month > 12 || day < 1)
+			return -ENODATA;
+
+		if (psp == POWER_SUPPLY_PROP_MANUFACTURE_YEAR)
+			val->intval = year;
+		else if (psp == POWER_SUPPLY_PROP_MANUFACTURE_MONTH)
+			val->intval = month;
+		else
+			val->intval = day;
+		return 0;
 	default:
 		return -EINVAL;
 	}

-- 
2.56.1

