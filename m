From: Karp Arabachyan <karpacho8@gmail.com>
Date: Tue, 15 Dec 2026 01:53:04 +0300
Subject: [PATCH] iio: magnetometer: ak8975: Fix the scale of the AK09918
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-ak8975-ak09918-asa-v1-1-5232d95399cc@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDMBCF4avIrA04CUbjVaSLUaftVFDJWBHEu
 xvb1eNbvP8A5Sis0GQHRN5EZZ4SMM+gf9P0YiNDMtjCerRYGhrrUN1ThIC1ISXDDh11vnSeK0j
 HJfJT9l+0ffyt3+7D/XqX4DwvVm/6hnYAAAA=
X-Change-ID: 20261215-ak8975-ak09918-asa-e313ab6536e7
To: Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>
Cc: =?utf-8?q?Barnab=C3=A1s_Cz=C3=A9m=C3=A1n?= <barnabas.czeman@mainlining.org>, 
 linux-iio@vger.kernel.org, Danila Tikhonov <danila@mainlining.org>, 
 stable@vger.kernel.org, Karp Arabachyan <karpacho8@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797288785; l=4175;
 i=karpacho8@gmail.com; s=20261214; h=from:subject:message-id;
 bh=6o+aDC6fnxMIBwihB2O/tEqa1/ZTwUNw9lInb2O5Zho=;
 b=NS/T7XJHLuu2nNNxg/HaUG3C9gJaOzv5pYMGHYFYN58NIesi091qXZb+nFALJJd/yD3yUeJGt
 iJEaR6E3TekCCJrYjlJujAgmg4Qhfn/LAc5K6OcHx7jdeF+UCDLcKek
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
it and use an ASA of 128, which means no adjustment.

Fixes: 89cf93bfb3be ("iio: magnetometer: ak8975: Add AK09118 support")
Cc: stable@vger.kernel.org
Signed-off-by: Karp Arabachyan <karpacho8@gmail.com>
---
Datasheet: https://www.akm.com/content/dam/documents/products/electronic-compass/ak09918c/ak09918c-en-datasheet.pdf
(register map in 11.2, CNTL2 modes in 11.3.8)

The AK09916 may be in the same position, but I have neither the chip
nor its datasheet, so this patch leaves it alone.

Tested on v7.3 on the phone with an earlier version of this change,
which skipped the fuse ROM by chip type; this version keeps that
behaviour in a field of ak_def. Rebased onto next-20261214, where it
builds without new warnings with W=1 (arm64) and passes checkpatch
--strict.

How this patch was made: the fix comes from my port of Linux to this
phone, whose code Claude (an AI coding assistant by Anthropic) and I
write together. I decided what to fix and how, and tested the fix on
the phone. The version posted here is Claude's work: Claude brought it
to upstream standards, rebased it onto linux-next, checked the facts
against the AK09918 datasheet and wrote this message. I have read the
code and I am responsible for it.
---
 drivers/iio/magnetometer/ak8975.c | 31 ++++++++++++++++++++++++++++---
 1 file changed, 28 insertions(+), 3 deletions(-)

diff --git a/drivers/iio/magnetometer/ak8975.c b/drivers/iio/magnetometer/ak8975.c
index 5e32a61ae..144933eaa 100644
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
@@ -631,6 +634,28 @@ static int ak8975_setup(struct ak8975_data *data)
 	if (ret < 0)
 		return dev_err_probe(dev, ret, "Error in setting power-down mode\n");
 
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
 	if (data->eoc_gpiod || client->irq > 0) {
 		ret = ak8975_setup_irq(data);
 		if (ret < 0)

---
base-commit: 18bc3012f24ca15c0650f707cbaf55e49d3d64f8
change-id: 20261215-ak8975-ak09918-asa-e313ab6536e7

Best regards,
--  
Karp Arabachyan <karpacho8@gmail.com>

