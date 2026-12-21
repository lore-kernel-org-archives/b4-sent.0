From: Erik Peterson <emcp@enser.io>
Date: Mon, 21 Dec 2026 08:11:22 +0000
Subject: [PATCH] power: supply: bq24190: use the BQ2429x input current
 limit steps
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-b4-bq2429x-iinlim-v1-1-f0e503b37277@enser.io>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/zWOTQ7CIBCFr9KwdqJMSGO9inEBdJAxShXQYBruL
 mhcfi/vbxWJIlMSh2EVkV6ceAkN5GYQ1utwJuC5scAdjhLlHowC80CFUwHmcOUbTDMq5aQb0Wn
 RcvdIjsu383j6cXqaC9nci7rD6ERgog7Wd6njNlDJ8F/pJs8pL/Hdn9VaPzDOQc6pAAAA
X-Change-ID: 20261218-b4-bq2429x-iinlim-9d244f1f62fa
To: Sebastian Reichel <sre@kernel.org>
Cc: linux-pm@vger.kernel.org, Erik Peterson <emcp@enser.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797840684; l=5463;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=VWsNsC6A4HOc17H6eQjFUiNVlrHNl/fA75ENU9IFhB8=;
 b=oZurCussLwdxBVuvrEoRrBzmWbBifQ5LA7fBV3OlT1UyMxXKbhmee1zayw9ikGFXzk5HDbqg7
 oRDhQAsAmvnBWAb0XBTED2hSxApynaA1SadMjocPeOaGJD/bHHJ2LJR
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

IINLIM step 4 is 1.2 A on the BQ2419x but 1 A on the BQ24296 and
BQ24297 (datasheet SLUSBP6D, REG00). The driver uses the BQ2419x table
for all of them, so on a BQ2429x it reports 1.2 A where the chip limits
to 1 A, and a request between 1 A and 1.2 A is rounded down to 900 mA.

Give each chip its input current limit table.

Prepared with help from an AI coding assistant.

Fixes: b150a703b56f ("power: supply: bq24190_charger: Add support for BQ24296")
Signed-off-by: Erik Peterson <emcp@enser.io>
---
Found by comparing the driver with the datasheet.

Tested on an Amazon Fire HD 7 (2014, MT8135) running next-20261218 with
further MT8135 patches that are not posted yet. The kernel was started by
kexec from the vendor 3.10 kernel; a cold boot was not tested.
The tablet has a BQ24297 and charges with this patch. The 1 A step itself
was not measured.
---
 drivers/power/supply/bq24190_charger.c | 25 ++++++++++++++++++++-----
 1 file changed, 20 insertions(+), 5 deletions(-)

diff --git a/drivers/power/supply/bq24190_charger.c b/drivers/power/supply/bq24190_charger.c
index 2eafd7c4bf84..17ea6b965bbc 100644
--- a/drivers/power/supply/bq24190_charger.c
+++ b/drivers/power/supply/bq24190_charger.c
@@ -167,10 +167,17 @@
  */
 
 /* REG00[2:0] (IINLIM) in uAh */
-static const int bq24190_isc_iinlim_values[] = {
+#define BQ24190_ISC_IINLIM_VALUES_LEN	8
+
+static const int bq24190_isc_iinlim_values[BQ24190_ISC_IINLIM_VALUES_LEN] = {
 	 100000,  150000,  500000,  900000, 1200000, 1500000, 2000000, 3000000
 };
 
+/* The BQ2429x step 4 is 1 A, not 1.2 A */
+static const int bq24296_isc_iinlim_values[BQ24190_ISC_IINLIM_VALUES_LEN] = {
+	 100000,  150000,  500000,  900000, 1000000, 1500000, 2000000, 3000000
+};
+
 /* REG02[7:2] (ICHG) in uAh */
 static const int bq24190_ccc_ichg_values[] = {
 	 512000,  576000,  640000,  704000,  768000,  832000,  896000,  960000,
@@ -248,6 +255,7 @@ struct bq24190_dev_info {
 
 struct bq24190_chip_info {
 	int ichg_array_size;
+	const int *iinlim_values;
 #ifdef CONFIG_REGULATOR
 	const struct regulator_desc *vbus_desc;
 #endif
@@ -1300,8 +1308,8 @@ static int bq24190_charger_get_iinlimit(struct bq24190_dev_info *bdi,
 	ret = bq24190_get_field_val(bdi, BQ24190_REG_ISC,
 			BQ24190_REG_ISC_IINLIM_MASK,
 			BQ24190_REG_ISC_IINLIM_SHIFT,
-			bq24190_isc_iinlim_values,
-			ARRAY_SIZE(bq24190_isc_iinlim_values), &iinlimit);
+			bdi->info->iinlim_values,
+			BQ24190_ISC_IINLIM_VALUES_LEN, &iinlimit);
 	if (ret < 0)
 		return ret;
 
@@ -1315,8 +1323,8 @@ static int bq24190_charger_set_iinlimit(struct bq24190_dev_info *bdi,
 	return bq24190_set_field_val(bdi, BQ24190_REG_ISC,
 			BQ24190_REG_ISC_IINLIM_MASK,
 			BQ24190_REG_ISC_IINLIM_SHIFT,
-			bq24190_isc_iinlim_values,
-			ARRAY_SIZE(bq24190_isc_iinlim_values), val->intval);
+			bdi->info->iinlim_values,
+			BQ24190_ISC_IINLIM_VALUES_LEN, val->intval);
 }
 
 static int bq24190_charger_get_batfet_ctrl(struct bq24190_dev_info *bdi,
@@ -2060,6 +2068,7 @@ static int bq24190_get_config(struct bq24190_dev_info *bdi)
 
 static const struct bq24190_chip_info bq24190_chip_info_tbl[] = {
 	[BQ24190] = {
+		.iinlim_values = bq24190_isc_iinlim_values,
 		.ichg_array_size = ARRAY_SIZE(bq24190_ccc_ichg_values),
 #ifdef CONFIG_REGULATOR
 		.vbus_desc = &bq24190_vbus_desc,
@@ -2071,6 +2080,7 @@ static const struct bq24190_chip_info bq24190_chip_info_tbl[] = {
 		.set_otg_vbus = bq24190_set_otg_vbus,
 	},
 	[BQ24192] = {
+		.iinlim_values = bq24190_isc_iinlim_values,
 		.ichg_array_size = ARRAY_SIZE(bq24190_ccc_ichg_values),
 #ifdef CONFIG_REGULATOR
 		.vbus_desc = &bq24190_vbus_desc,
@@ -2082,6 +2092,7 @@ static const struct bq24190_chip_info bq24190_chip_info_tbl[] = {
 		.set_otg_vbus = bq24190_set_otg_vbus,
 	},
 	[BQ24192i] = {
+		.iinlim_values = bq24190_isc_iinlim_values,
 		.ichg_array_size = ARRAY_SIZE(bq24190_ccc_ichg_values),
 #ifdef CONFIG_REGULATOR
 		.vbus_desc = &bq24190_vbus_desc,
@@ -2093,6 +2104,7 @@ static const struct bq24190_chip_info bq24190_chip_info_tbl[] = {
 		.set_otg_vbus = bq24190_set_otg_vbus,
 	},
 	[BQ24193] = {
+		.iinlim_values = bq24190_isc_iinlim_values,
 		.ichg_array_size = ARRAY_SIZE(bq24190_ccc_ichg_values),
 #ifdef CONFIG_REGULATOR
 		.vbus_desc = &bq24190_vbus_desc,
@@ -2104,6 +2116,7 @@ static const struct bq24190_chip_info bq24190_chip_info_tbl[] = {
 		.set_otg_vbus = bq24190_set_otg_vbus,
 	},
 	[BQ24196] = {
+		.iinlim_values = bq24190_isc_iinlim_values,
 		.ichg_array_size = ARRAY_SIZE(bq24190_ccc_ichg_values),
 #ifdef CONFIG_REGULATOR
 		.vbus_desc = &bq24190_vbus_desc,
@@ -2115,6 +2128,7 @@ static const struct bq24190_chip_info bq24190_chip_info_tbl[] = {
 		.set_otg_vbus = bq24190_set_otg_vbus,
 	},
 	[BQ24296] = {
+		.iinlim_values = bq24296_isc_iinlim_values,
 		.ichg_array_size = BQ24296_CCC_ICHG_VALUES_LEN,
 #ifdef CONFIG_REGULATOR
 		.vbus_desc = &bq24296_vbus_desc,
@@ -2126,6 +2140,7 @@ static const struct bq24190_chip_info bq24190_chip_info_tbl[] = {
 		.set_otg_vbus = bq24296_set_otg_vbus,
 	},
 	[BQ24297] = {
+		.iinlim_values = bq24296_isc_iinlim_values,
 		.ichg_array_size = BQ24296_CCC_ICHG_VALUES_LEN,
 #ifdef CONFIG_REGULATOR
 		.vbus_desc = &bq24296_vbus_desc,

---
base-commit: 1c7085b7b1c1af7a491a7c8275f02acb853e4045
change-id: 20261218-b4-bq2429x-iinlim-9d244f1f62fa

Best regards,
--  
Erik Peterson <emcp@enser.io>

