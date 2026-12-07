From: Lars Schellhas van Kisfeld <lars.schellhas-van-kisfeld@schellhasconsulting.de>
Date: Mon, 07 Dec 2026 16:22:07 +0100
Subject: [PATCH 1/8] platform/surface: aggregator_registry: Add thermal
 sensors and fan speed for Surface Book 3
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-surface-sb3-dptf-v1-1-491025abc4f8@schellhasconsulting.de>
References: <20261207-surface-sb3-dptf-v1-0-491025abc4f8@schellhasconsulting.de>
In-Reply-To: <20261207-surface-sb3-dptf-v1-0-491025abc4f8@schellhasconsulting.de>
To: Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>, 
 Maximilian Luz <luzmaximilian@gmail.com>, 
 Guenter Roeck <linux@roeck-us.net>, Sebastian Reichel <sre@kernel.org>, 
 Ivor Wanders <ivor@iwanders.net>
Cc: platform-driver-x86@vger.kernel.org, linux-hwmon@vger.kernel.org, 
 linux-pm@vger.kernel.org, 
 Lars Schellhas van Kisfeld <lars.schellhas-van-kisfeld@schellhasconsulting.de>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796656965; l=2184;
 i=lars.schellhas-van-kisfeld@schellhasconsulting.de; s=20261207;
 h=from:subject:message-id; bh=xiyyQAAEiYk1KCtR9uQAfYe5Nz2vVt2q2PA70rt0LNk=;
 b=Y6TZa4MMh/+7QgeFMNcFHUcglaLQ7yXwafq0h9m22MmbWRl+TklbCE2FZPftg0F3yyDB8i8xG
 bE2K5rA4Rx/BMQ3M4S2ZRtVE5Iw8m3WOvJb4foJwop/WhCOf+DS9GlV
X-Developer-Key: i=lars.schellhas-van-kisfeld@schellhasconsulting.de;
 a=ed25519; pk=mSRCyYurZdwIu/eF39qDn4p3VlBLoMsUxko24cXSMck=
X-Endpoint-Received: by B4 Relay for lars.schellhas-van-kisfeld@schellhasconsulting.de/20261207 with auth_id=1782
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Surface Book 3 EC provides the same thermal sensor (TMP, function 2)
and fan speed (FAN, instance 1) interfaces as the newer devices that
already list them, but the Surface Book 3 node group does not include
them. Add both nodes so that surface_temp and surface_fan can bind.

Tested on a Surface Book 3 (15", i7-1065G7) by registering the same two
nodes from an out-of-tree module: surface_temp exposes the nine EC
sensors (I_RTS1 to I_RTS8 and I_VTS1, names reported by the EC) and
surface_fan reports the fan speed. The values match the raw EC readings
obtained through the SSAM cdev.

The fan maximum already follows the platform profile on this device
(about 6000 to 8000 rpm from low-power to performance), so keep the
platform profile node without the has_fan property.

The 13.5" Surface Book 3 has the same ACPI ID (MSHW0117) and therefore
gets the same nodes. It has not been tested. Its Windows power
management configuration reads the same sensors, and surface_fan sends
no request at probe time, so should a variant have no fan, only reading
its fan1_input is affected.

The analysis, the out-of-tree test module and this changelog were
prepared with the help of an AI coding assistant (Claude, Anthropic).
I reviewed the change and tested it on the device as described above.

Link: https://github.com/linux-surface/kernel/issues/117
Signed-off-by: Lars Schellhas van Kisfeld <lars.schellhas-van-kisfeld@schellhasconsulting.de>
---
 drivers/platform/surface/surface_aggregator_registry.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/drivers/platform/surface/surface_aggregator_registry.c b/drivers/platform/surface/surface_aggregator_registry.c
index 088bfc4bd..c292ca26d 100644
--- a/drivers/platform/surface/surface_aggregator_registry.c
+++ b/drivers/platform/surface/surface_aggregator_registry.c
@@ -241,6 +241,8 @@ static const struct software_node *ssam_node_group_sb3[] = {
 	&ssam_node_bat_main,
 	&ssam_node_bat_sb3base,
 	&ssam_node_tmp_perf_profile,
+	&ssam_node_tmp_sensors,
+	&ssam_node_fan_speed,
 	&ssam_node_bas_dtx,
 	&ssam_node_hid_base_keyboard,
 	&ssam_node_hid_base_touchpad,

-- 
2.43.0

