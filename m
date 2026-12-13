From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:03:59 +0530
Subject: [PATCH 3/5] thermal: mediatek: lvts: Make the temperature factor
 per sensor
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-thermal-v1-3-0629a8ab2e4b@yahoo.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150837; l=5250;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=Z9kWTH9J7o17nP5CnBX4Jmfel4jlUm1xtjaas5hyHSg=;
 b=c8FLZ+Y7IAVA5aCOxmKEjzzVACgyakYvdKXL1nfzcgAlSFmoQy4RR3ao/Qm98Wp+Q0LcUlA40
 m6MnKHpv9wJBMDtfDDQJNVSFuRdLhwTwWTjxMUV1me6VeNENIWP11AU
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The conversion between raw values and temperatures uses a single
temperature factor per SoC. On MT6983 the factor (the slope of the
conversion) is calibrated per sensor, from values in the efuse.

Keep a temperature factor in each sensor, initialised from the SoC one,
and use it for the conversions. The high and low interrupt thresholds of
a controller are shared by its sensors, so convert them with the factor
of the sensor that sets them.

No functional change for the existing SoCs.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 drivers/thermal/mediatek/lvts_thermal.c | 36 ++++++++++++++++++++++++---------
 1 file changed, 27 insertions(+), 9 deletions(-)

diff --git a/drivers/thermal/mediatek/lvts_thermal.c b/drivers/thermal/mediatek/lvts_thermal.c
index 82707be97570..00ad9dc6159f 100644
--- a/drivers/thermal/mediatek/lvts_thermal.c
+++ b/drivers/thermal/mediatek/lvts_thermal.c
@@ -170,6 +170,7 @@ struct lvts_sensor {
 	void __iomem *base;
 	int id;
 	int dt_id;
+	int temp_factor;
 	int low_thresh;
 	int high_thresh;
 };
@@ -303,14 +304,18 @@ static inline int lvts_debugfs_init(struct device *dev,
 
 #endif
 
-static int lvts_raw_to_temp(u32 raw_temp, const struct lvts_data *lvts_data)
+static int lvts_raw_to_temp(u32 raw_temp, const struct lvts_sensor *lvts_sensor,
+			    const struct lvts_data *lvts_data)
 {
-	return lvts_data->ops->lvts_raw_to_temp(raw_temp & 0xFFFF, lvts_data->temp_factor);
+	return lvts_data->ops->lvts_raw_to_temp(raw_temp & 0xFFFF,
+						lvts_sensor->temp_factor);
 }
 
-static u32 lvts_temp_to_raw(int temperature, const struct lvts_data *lvts_data)
+static u32 lvts_temp_to_raw(int temperature, const struct lvts_sensor *lvts_sensor,
+			    const struct lvts_data *lvts_data)
 {
-	return lvts_data->ops->lvts_temp_to_raw(temperature, lvts_data->temp_factor);
+	return lvts_data->ops->lvts_temp_to_raw(temperature,
+						lvts_sensor->temp_factor);
 }
 
 static int lvts_raw_to_temp_mt7988(u32 raw_temp, int temp_factor)
@@ -380,7 +385,7 @@ static int lvts_get_temp(struct thermal_zone_device *tz, int *temp)
 	if (rc)
 		return -EAGAIN;
 
-	*temp = lvts_raw_to_temp(value, lvts_data);
+	*temp = lvts_raw_to_temp(value, lvts_sensor, lvts_data);
 
 	return 0;
 }
@@ -446,8 +451,10 @@ static void lvts_update_irq_mask(struct lvts_ctrl *lvts_ctrl)
 }
 
 static void lvts_recompute_thresh(struct lvts_ctrl *lvts_ctrl,
-				  int *low, int *high)
+				  int *low, int *high,
+				  const struct lvts_sensor **owner)
 {
+	const struct lvts_sensor *high_owner = NULL, *low_owner = NULL;
 	bool has_high = false;
 	bool has_low = false;
 	int best_high = INT_MIN;
@@ -468,11 +475,13 @@ static void lvts_recompute_thresh(struct lvts_ctrl *lvts_ctrl,
 				has_high = true;
 				best_high = s_high;
 				best_high_low = s_low;
+				high_owner = &lvts_ctrl->sensors[i];
 			}
 		} else if (s_low != -INT_MAX && s_low != INT_MIN) {
 			if (!has_low || s_low > best_low) {
 				has_low = true;
 				best_low = s_low;
+				low_owner = &lvts_ctrl->sensors[i];
 			}
 		}
 	}
@@ -480,9 +489,11 @@ static void lvts_recompute_thresh(struct lvts_ctrl *lvts_ctrl,
 	if (has_high) {
 		*low = best_high_low;
 		*high = best_high;
+		*owner = high_owner;
 	} else if (has_low) {
 		*low = best_low;
 		*high = INT_MAX;
+		*owner = low_owner;
 	} else {
 		*low = -INT_MAX;
 		*high = INT_MAX;
@@ -496,6 +507,7 @@ static int lvts_set_trips(struct thermal_zone_device *tz, int low, int high)
 						   sensors[lvts_sensor->id]);
 	const struct lvts_data *lvts_data = lvts_ctrl->lvts_data;
 	void __iomem *base = lvts_sensor->base;
+	const struct lvts_sensor *owner;
 	bool should_update_thresh;
 	int new_low, new_high;
 
@@ -504,14 +516,19 @@ static int lvts_set_trips(struct thermal_zone_device *tz, int low, int high)
 	lvts_sensor->low_thresh = low;
 	lvts_sensor->high_thresh = high;
 
-	lvts_recompute_thresh(lvts_ctrl, &new_low, &new_high);
+	/*
+	 * The thresholds are shared by all sensors of the controller, but the
+	 * raw value depends on the calibration of the sensor that owns them.
+	 */
+	owner = lvts_sensor;
+	lvts_recompute_thresh(lvts_ctrl, &new_low, &new_high, &owner);
 	should_update_thresh = new_low != lvts_ctrl->low_thresh ||
 			       new_high != lvts_ctrl->high_thresh;
 
 	if (should_update_thresh) {
 		u32 raw_low = lvts_temp_to_raw(new_low != -INT_MAX ? new_low :
 					       LVTS_MINIMUM_THRESHOLD,
-					       lvts_data);
+					       owner, lvts_data);
 
 		lvts_mask_offset_irqs(lvts_ctrl);
 
@@ -532,7 +549,7 @@ static int lvts_set_trips(struct thermal_zone_device *tz, int low, int high)
 		writel(raw_low, LVTS_OFFSETL(base));
 
 		if (new_high != INT_MAX) {
-			u32 raw_high = lvts_temp_to_raw(new_high, lvts_data);
+			u32 raw_high = lvts_temp_to_raw(new_high, owner, lvts_data);
 
 			/*
 			 * High offset temperature threshold
@@ -769,6 +786,7 @@ static int lvts_sensor_init(struct device *dev, struct lvts_ctrl *lvts_ctrl,
 			break;
 		}
 
+		lvts_sensor[i].temp_factor = lvts_ctrl->lvts_data->temp_factor;
 		lvts_sensor[i].low_thresh = INT_MIN;
 		lvts_sensor[i].high_thresh = INT_MIN;
 	}

-- 
2.56.1

