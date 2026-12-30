From: Karp Arabachyan <karpacho8@gmail.com>
Date: Wed, 30 Dec 2026 19:51:36 +0300
Subject: [PATCH v2] iio: magnetometer: ak8975: Fix the scale of the AK09918
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261230-ak8975-ak09918-asa-v2-1-739287cae196@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32NwQ6CMBBEf4Xs2Rq2TYF68j8Mh1JWWBVqWiQaw
 r9L8e5p8pKZeQtECkwRTtkCgWaO7McN5CED19uxI8HtxiBzWaBELey9MmWK3BishI1WkEJlm0K
 rgkrYhs9AV37vp5f6x/HV3MhN6Sk1eo6TD5/dOmPq/RXMKFBoqWRrtDLGuXM3WH4cnR+gXtf1C
 0Fd3oPGAAAA
X-Change-ID: 20261215-ak8975-ak09918-asa-e313ab6536e7
To: Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>
Cc: =?utf-8?q?Barnab=C3=A1s_Cz=C3=A9m=C3=A1n?= <barnabas.czeman@mainlining.org>, 
 linux-iio@vger.kernel.org, Danila Tikhonov <danila@mainlining.org>, 
 stable@vger.kernel.org, Karp Arabachyan <karpacho8@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798649497; l=4457;
 i=karpacho8@gmail.com; s=20261214; h=from:subject:message-id;
 bh=GlzPT3pj9XJJtf5Mfo0QhCOkt2Wi3OdULdPVfvmpPDc=;
 b=/fHc1qdtiyZeU2eDRGyollqlBaJAqjya+bWZGmpNwN/IFwfjCY/weO0kmpcPOTg3ARdQ7vrtp
 aIA7obh0RJFCost+dm8JG5UpmA3wDcERY0aHf9q/yhPXeEfoeAciQcf
X-Developer-Key: i=karpacho8@gmail.com; a=ed25519;
 pk=isAeDsLzAggQuxLMx36bYb1MGG32Hqe0nigmU/noZRY=
X-Endpoint-Received: by B4 Relay for karpacho8@gmail.com/20261214 with auth_id=1881
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The AK09918 is handled like the AK09912, so at probe the driver writes
the AK09912's fuse ROM access mode (0x1f) to CNTL2 and reads the
sensitivity adjustment values (ASA) from registers 0x60-0x62. The
AK09918 datasheet lists neither that mode nor those registers: the
chip has no fuse ROM, and its sensitivity is fixed at 0.15 uT/LSB. On
a Samsung Galaxy A13 those registers read 0xff, so the reported scale
is (255 + 128) / 256 = 1.5 times the true one.

Mark the AK09918 as having no fuse ROM, skip the fuse ROM access for
it and use an ASA of 128, which means no adjustment. Setting power-down
mode, so far a part of reading the fuse ROM, stays for all the chips.

Fixes: 89cf93bfb3be ("iio: magnetometer: ak8975: Add AK09118 support")
Cc: stable@vger.kernel.org
Signed-off-by: Karp Arabachyan <karpacho8@gmail.com>
---
Datasheet: https://www.akm.com/content/dam/documents/products/electronic-compass/ak09918c/ak09918c-en-datasheet.pdf
(register map in 11.2, CNTL2 modes in 11.3.8)

The AK09916 may be in the same position, but I have neither the chip
nor its datasheet, so this patch leaves it alone.

Tested on the phone with v7.3, using an earlier version of this patch
that writes the same registers in the same order.

The fix comes from my port of Linux to this phone, written together with
Claude (an AI coding assistant by Anthropic). Claude wrote the upstream
version and the commit message. I reviewed the code and moved the
power-down write in v2, as Claude suggested.
---
Changes in v2:
- Set power-down mode at probe for the AK09918 too (Sashiko, Jonathan)
- Link to v1: https://patch.msgid.link/20261215-ak8975-ak09918-asa-v1-1-5232d95399cc@gmail.com

To: Jonathan Cameron <jic23@kernel.org>
To: David Lechner <dlechner@baylibre.com>
To: Nuno Sá <nuno.sa@analog.com>
To: Andy Shevchenko <andy@kernel.org>
Cc: linux-iio@vger.kernel.org
---
 drivers/iio/magnetometer/ak8975.c | 33 +++++++++++++++++++++++++++++----
 1 file changed, 29 insertions(+), 4 deletions(-)

diff --git a/drivers/iio/magnetometer/ak8975.c b/drivers/iio/magnetometer/ak8975.c
index 5e32a61ae..78d21f309 100644
--- a/drivers/iio/magnetometer/ak8975.c
+++ b/drivers/iio/magnetometer/ak8975.c
@@ -23,6 +23,7 @@
 #include <linux/pm_runtime.h>
 #include <linux/property.h>
 #include <linux/regulator/consumer.h>
+#include <linux/string.h>
 #include <linux/time.h>
 #include <linux/types.h>
 #include <linux/wait.h>
@@ -245,6 +246,7 @@ struct ak_def {
 	u8 ctrl_masks[MASK_END];
 	u8 ctrl_modes[MODE_END];
 	u8 data_regs[3];
+	bool no_fuse_rom;
 };
 
 static const struct ak_def ak_def_array[] = {
@@ -400,6 +402,8 @@ static const struct ak_def ak_def_array[] = {
 			AK09912_REG_HXL,
 			AK09912_REG_HYL,
 			AK09912_REG_HZL},
+		/* Sensitivity is fixed at 0.15 uT/LSB, there is no ASA */
+		.no_fuse_rom = true,
 	}
 };
 
@@ -602,10 +606,9 @@ static int ak8975_setup_irq(struct ak8975_data *data)
 }
 
 /*
- * Perform some start-of-day setup, including reading the asa calibration
- * values and caching them.
+ * Read the sensitivity adjustment values from the fuse ROM.
  */
-static int ak8975_setup(struct ak8975_data *data)
+static int ak8975_read_asa(struct ak8975_data *data)
 {
 	struct i2c_client *client = data->client;
 	struct device *dev = &client->dev;
@@ -626,7 +629,29 @@ static int ak8975_setup(struct ak8975_data *data)
 	if (ret != sizeof(data->asa))
 		return dev_err_probe(dev, -EIO, "Error reading asa data\n");
 
-	/* After reading fuse ROM data set power-down mode */
+	return 0;
+}
+
+/*
+ * Perform some start-of-day setup, including reading the asa calibration
+ * values and caching them.
+ */
+static int ak8975_setup(struct ak8975_data *data)
+{
+	struct i2c_client *client = data->client;
+	struct device *dev = &client->dev;
+	int ret;
+
+	if (data->def->no_fuse_rom) {
+		/* ASA = 128 means no adjustment in raw_to_gauss() */
+		memset(data->asa, 128, sizeof(data->asa));
+	} else {
+		ret = ak8975_read_asa(data);
+		if (ret)
+			return ret;
+	}
+
+	/* Leave the chip in power-down mode until the first reading */
 	ret = ak8975_set_mode(data, POWER_DOWN);
 	if (ret < 0)
 		return dev_err_probe(dev, ret, "Error in setting power-down mode\n");

---
base-commit: 18bc3012f24ca15c0650f707cbaf55e49d3d64f8
change-id: 20261215-ak8975-ak09918-asa-e313ab6536e7

Best regards,
--  
Karp Arabachyan <karpacho8@gmail.com>

