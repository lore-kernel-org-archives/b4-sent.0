From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:04:00 +0530
Subject: [PATCH 4/5] thermal: mediatek: lvts: Support per controller RC
 calibration data
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-thermal-v1-4-0629a8ab2e4b@yahoo.com>
References: <20261213-aries-thermal-v1-0-0629a8ab2e4b@yahoo.com>
In-Reply-To: <20261213-aries-thermal-v1-0-0629a8ab2e4b@yahoo.com>
To: "Rafael J. Wysocki" <rafael@kernel.org>, 
 Daniel Lezcano <daniel.lezcano@kernel.org>, Zhang Rui <rui.zhang@intel.com>, 
 Lukasz Luba <lukasz.luba@arm.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Balsam CHIHI <bchihi@baylibre.com>, Laxman Dewangan <ldewangan@nvidia.com>
Cc: linux-pm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150837; l=3060;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=P+SKTPoEwFQrA6mE2z2UyUjYBtX0MI7AG9rjWzvIYU8=;
 b=tyNrbPvkOZymirrGEdP3MDdtd2rzSJZamMcb9LQMgPdT3bAzndFQenPiWp2KFFiHk+uRHNYnS
 VPWj3J6b95EDzt0IwbypXLeAbPwk6ArwG54YpHeKFBV6eDJum3hGxdM
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Besides the per sensor calibration values, the efuse of the MT6983 holds
a resistor-capacitor count for each controller, from which the
calibration of each of its sensors is derived along with the per sensor
resistor count.

Add optional efuse offsets for such a per controller value, and an
optional platform operation computing the calibration of a sensor from
both, which can also set its temperature factor.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 drivers/thermal/mediatek/lvts_thermal.c | 26 ++++++++++++++++++++++++++
 1 file changed, 26 insertions(+)

diff --git a/drivers/thermal/mediatek/lvts_thermal.c b/drivers/thermal/mediatek/lvts_thermal.c
index 00ad9dc6159f..c3e41a7f58f6 100644
--- a/drivers/thermal/mediatek/lvts_thermal.c
+++ b/drivers/thermal/mediatek/lvts_thermal.c
@@ -126,6 +126,7 @@ struct lvts_sensor_data {
 
 struct lvts_ctrl_data {
 	struct lvts_sensor_data lvts_sensor[LVTS_SENSOR_MAX];
+	u8 rc_cal_offsets[LVTS_MAX_CAL_OFFSETS];
 	u8 valid_sensor_mask;
 	int offset;
 	enum lvts_msr_mode mode;
@@ -143,9 +144,13 @@ struct lvts_ctrl_data {
 			continue; \
 		else
 
+struct lvts_sensor;
+
 struct lvts_platform_ops {
 	int (*lvts_raw_to_temp)(u32 raw_temp, int temp_factor);
 	u32 (*lvts_temp_to_raw)(int temperature, int temp_factor);
+	u32 (*lvts_sensor_calibrate)(struct lvts_sensor *lvts_sensor,
+				     u32 calib, u32 rc_calib);
 };
 
 struct lvts_data {
@@ -154,6 +159,7 @@ struct lvts_data {
 	const u32 *conn_cmd;
 	const u32 *init_cmd;
 	int num_cal_offsets;
+	int num_rc_cal_offsets;
 	int num_lvts_ctrl;
 	int num_conn_cmd;
 	int num_init_cmd;
@@ -915,12 +921,28 @@ static int lvts_calibration_init(struct device *dev, struct lvts_ctrl *lvts_ctrl
 					size_t calib_len)
 {
 	const struct lvts_data *lvts_data = lvts_ctrl->lvts_data;
+	u32 rc_calib = 0;
 	int i, ret;
 	u32 gt;
 
 	/* A zero value for gt means that device has invalid efuse data */
 	gt = (((u32 *)efuse_calibration)[0] >> lvts_data->gt_calib_bit_offset) & 0xff;
 
+	/* Some controllers also have a resistor-capacitor count in the efuse */
+	if (lvts_data->num_rc_cal_offsets) {
+		struct lvts_sensor_data rc = { 0 };
+
+		memcpy(rc.cal_offsets, lvts_ctrl_data->rc_cal_offsets,
+		       sizeof(rc.cal_offsets));
+
+		ret = lvts_decode_sensor_calibration(&rc, efuse_calibration,
+						     calib_len,
+						     lvts_data->num_rc_cal_offsets,
+						     &rc_calib);
+		if (ret)
+			return ret;
+	}
+
 	lvts_for_each_valid_sensor(i, lvts_ctrl_data) {
 		const struct lvts_sensor_data *sensor =
 					&lvts_ctrl_data->lvts_sensor[i];
@@ -933,6 +955,10 @@ static int lvts_calibration_init(struct device *dev, struct lvts_ctrl *lvts_ctrl
 		if (ret)
 			return ret;
 
+		if (gt && lvts_data->ops->lvts_sensor_calibrate)
+			calib = lvts_data->ops->lvts_sensor_calibrate(&lvts_ctrl->sensors[i],
+								      calib, rc_calib);
+
 		if (gt) {
 			lvts_ctrl->calibration[i] = calib;
 			if (lvts_ctrl->lvts_data->msr_offset)

-- 
2.56.1

