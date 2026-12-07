From: Lars Schellhas van Kisfeld <lars.schellhas-van-kisfeld@schellhasconsulting.de>
Date: Mon, 07 Dec 2026 16:22:11 +0100
Subject: [PATCH 5/8] platform/surface: aggregator_registry: Add base fans
 for Surface Book 3
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-surface-sb3-dptf-v1-5-491025abc4f8@schellhasconsulting.de>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796656965; l=2453;
 i=lars.schellhas-van-kisfeld@schellhasconsulting.de; s=20261207;
 h=from:subject:message-id; bh=uNsXzbL8EXvgLMjieTOh4olNE0rgoSGw1sfBpfLZog8=;
 b=3Kz+2D+Ng2N3boN8Ovtv6SM0d1iGknBmR3+SUB+vgBB0wzDAg1SllXKkRoWvgjR3iYEb31t16
 djMPAmAxPmgBYZIMZwsgS+D0MuALrAz+5ikAz1SXz0gVnuGaLpGUXdD
X-Developer-Key: i=lars.schellhas-van-kisfeld@schellhasconsulting.de;
 a=ed25519; pk=mSRCyYurZdwIu/eF39qDn4p3VlBLoMsUxko24cXSMck=
X-Endpoint-Received: by B4 Relay for lars.schellhas-van-kisfeld@schellhasconsulting.de/20261207 with auth_id=1782
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Surface Book 3 base has two fans on the KIP target (instances 1 and
2), which start up under dGPU load. Add their fan speed nodes below the
base hub, like the other base devices, so that surface_fan can bind to
them.

Tested on a Surface Book 3 (15", i7-1065G7) by registering the same
nodes below the base hub from an out-of-tree module, together with the
surface_fan match entries from the previous patch: two more surface_fan
hwmon devices appear for the base fans.

The 13.5" Surface Book 3 shares the ACPI ID (MSHW0117) and has not been
tested. surface_fan sends no request at probe time, so should a variant
have no fan in the base, only reading the fan1_input of that node is
affected.

The analysis, the out-of-tree test module and this changelog were
prepared with the help of an AI coding assistant (Claude, Anthropic).
I reviewed the change and tested it on the device as described above.

Link: https://github.com/linux-surface/kernel/issues/117
Signed-off-by: Lars Schellhas van Kisfeld <lars.schellhas-van-kisfeld@schellhasconsulting.de>
---
 drivers/platform/surface/surface_aggregator_registry.c | 13 +++++++++++++
 1 file changed, 13 insertions(+)

diff --git a/drivers/platform/surface/surface_aggregator_registry.c b/drivers/platform/surface/surface_aggregator_registry.c
index 24cee5a72..1967376ae 100644
--- a/drivers/platform/surface/surface_aggregator_registry.c
+++ b/drivers/platform/surface/surface_aggregator_registry.c
@@ -107,6 +107,17 @@ static const struct software_node ssam_node_fan_speed = {
 	.parent = &ssam_node_root,
 };
 
+/* Fan speed functions of the Surface Book 3 base (KIP, two fans). */
+static const struct software_node ssam_node_fan_speed_sb3base_1 = {
+	.name = "ssam:01:05:02:01:01",
+	.parent = &ssam_node_hub_base,
+};
+
+static const struct software_node ssam_node_fan_speed_sb3base_2 = {
+	.name = "ssam:01:05:02:02:01",
+	.parent = &ssam_node_hub_base,
+};
+
 /* Tablet-mode switch via KIP subsystem. */
 static const struct software_node ssam_node_kip_tablet_switch = {
 	.name = "ssam:01:0e:01:00:01",
@@ -250,6 +261,8 @@ static const struct software_node *ssam_node_group_sb3[] = {
 	&ssam_node_tmp_sensors,
 	&ssam_node_tmp_sensors_sb3base,
 	&ssam_node_fan_speed,
+	&ssam_node_fan_speed_sb3base_1,
+	&ssam_node_fan_speed_sb3base_2,
 	&ssam_node_bas_dtx,
 	&ssam_node_hid_base_keyboard,
 	&ssam_node_hid_base_touchpad,

-- 
2.43.0

