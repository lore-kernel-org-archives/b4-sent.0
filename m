From: Ilia Snezhkov <iasnezhkov@gmail.com>
To: daniel.lezcano@kernel.org, rafael@kernel.org, rui.zhang@intel.com, 
 lukasz.luba@arm.com
Cc: matthias.bgg@gmail.com, angelogioacchino.delregno@collabora.com, 
 bchihi@baylibre.com, nfraprado@collabora.com, linux-pm@vger.kernel.org, 
 linux-mediatek@lists.infradead.org, linux-arm-kernel@lists.infradead.org, 
 phone-devel@vger.kernel.org, linux-kernel@vger.kernel.org
Subject: [PATCH v2 5/5] thermal/drivers/mediatek/lvts: skip sensors without
 tz in IRQ
Date: Thu, 03 Dec 2026 02:20:01 +0000
Message-Id: <20261203021956.43607-6-iasnezhkov@gmail.com>
In-Reply-To: <20261203021956.43607-1-iasnezhkov@gmail.com>
References: <20261203021956.43607-1-iasnezhkov@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796264396; l=1558;
 i=iasnezhkov@gmail.com; s=mindone2026; h=from:subject:message-id;
 bh=7TChn4l99NNGihwGGvCYvs3sRGCZRS4rLPvfIWBRZDM=;
 b=mbOE2WQwaz4tX6moy/xgS/2ys8UzcRA3D7N/2k7TYWchhuG32OKwRtuDYtaSzH16RKFRklKwa
 Je4z5Zfzd8nApRACEdA+kEUe8OWZbfUGT7MYPeGcoobbA8enGyLH2Oj
X-Developer-Key: i=iasnezhkov@gmail.com; a=ed25519;
 pk=hQgXfiWi4ukk2jh4BHu1vRVhg9BUivo//AFp50AKMag=
X-Endpoint-Received: by B4 Relay for iasnezhkov@gmail.com/mindone2026 with auth_id=1643
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

lvts_ctrl_start() skips sensors absent from valid_sensor_mask as well
as sensors whose thermal zone is not present in the device tree
(-ENODEV), leaving lvts_ctrl->sensors[i].tz as NULL.

lvts_ctrl_irq_handler(), however, loops over all four sensor slots and
passes lvts_ctrl->sensors[i].tz unconditionally to
thermal_zone_device_update(), which dereferences tz immediately if a
status bit for an unpopulated sensor slot is set in LVTS_MONINTSTS.

Check lvts_ctrl->sensors[i].tz before calling
thermal_zone_device_update() while still acknowledging the status bit
with W1C.

Fixes: f5f633b18234 ("thermal/drivers/mediatek: Add the Low Voltage Thermal Sensor driver")
Signed-off-by: Ilia Snezhkov <iasnezhkov@gmail.com>
---
No code changes since v1.
Found and drafted with an AI coding assistant.

 drivers/thermal/mediatek/lvts_thermal.c | 5 +++--
 1 file changed, 3 insertions(+), 2 deletions(-)

diff --git a/drivers/thermal/mediatek/lvts_thermal.c b/drivers/thermal/mediatek/lvts_thermal.c
index 7b4ede8..82707be 100644
--- a/drivers/thermal/mediatek/lvts_thermal.c
+++ b/drivers/thermal/mediatek/lvts_thermal.c
@@ -642,8 +642,9 @@ static irqreturn_t lvts_ctrl_irq_handler(struct lvts_ctrl *lvts_ctrl)
 		if (!(value & masks[i]))
 			continue;
 
-		thermal_zone_device_update(lvts_ctrl->sensors[i].tz,
-					   THERMAL_TRIP_VIOLATED);
+		if (lvts_ctrl->sensors[i].tz)
+			thermal_zone_device_update(lvts_ctrl->sensors[i].tz,
+						   THERMAL_TRIP_VIOLATED);
 		iret = IRQ_HANDLED;
 	}
 
-- 
2.54.0 (Apple Git-157)


