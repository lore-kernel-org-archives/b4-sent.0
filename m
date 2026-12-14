From: Lars Schellhas van Kisfeld <lars.schellhas-van-kisfeld@schellhasconsulting.de>
Date: Mon, 14 Dec 2026 09:11:56 +0100
Subject: [PATCH v2 6/8] platform/surface: aggregator_registry: Add has_dptf
 property for battery and AC
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-surface-sb3-dptf-v2-6-7d845d21032c@schellhasconsulting.de>
References: <20261214-surface-sb3-dptf-v2-0-7d845d21032c@schellhasconsulting.de>
In-Reply-To: <20261214-surface-sb3-dptf-v2-0-7d845d21032c@schellhasconsulting.de>
To: Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>, 
 Maximilian Luz <luzmaximilian@gmail.com>, 
 Guenter Roeck <linux@roeck-us.net>, Sebastian Reichel <sre@kernel.org>, 
 Ivor Wanders <ivor@iwanders.net>
Cc: platform-driver-x86@vger.kernel.org, linux-hwmon@vger.kernel.org, 
 linux-pm@vger.kernel.org, 
 Lars Schellhas van Kisfeld <lars.schellhas-van-kisfeld@schellhasconsulting.de>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797235919; l=12474;
 i=lars.schellhas-van-kisfeld@schellhasconsulting.de; s=20261207;
 h=from:subject:message-id; bh=ukh9Mt48bKdoSK2m1WsG0tL3S/tjQw/g4OOAQsmn3ps=;
 b=ctlDkQ/0aL2VDJToTjSLfil7i0chlz0sOonGdJxLfwFdVx41PIoe3bD7x1yaZAcbhepNLhNGh
 3TCZCkz2HerBBoNQvFFpA2W3jJSWsUmkw9v5h8WjAC5w47v2F8y8OD8
X-Developer-Key: i=lars.schellhas-van-kisfeld@schellhasconsulting.de;
 a=ed25519; pk=mSRCyYurZdwIu/eF39qDn4p3VlBLoMsUxko24cXSMck=
X-Endpoint-Received: by B4 Relay for lars.schellhas-van-kisfeld@schellhasconsulting.de/20261207 with auth_id=1782
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The battery subsystem of the Surface Aggregator Module EC has two DPTF
commands: the battery data (command 0x53) and the adapter rating
(command 0x0f). Not every EC supports them. An EC that does not support
a command does not answer it, so the request runs into a timeout and the
drivers cannot find out about the support by sending the request.

Add software nodes for the AC adapter and the primary battery with the
boolean property "has_dptf", and use them in the groups of the devices
whose EC supports the commands, including both Surface Book 3 groups.
The secondary battery of the Surface Book 3 gets the property as well.
The surface_battery and surface_charger drivers send the requests only
if the property is set (next patches).

Surface Laptop 3 (15", AMD) and 4 and Surface Pro 7+ shared a group with
devices that have no evidence (see below). They get their own group with
the property, and the devices without evidence stay on the old one. The
group of Surface Pro 9, 10 and 11 (Intel) gets the property in place.
Surface Pro 12 (Intel) used that group as well and moves to a group of
its own without the property.

Devices that get the property, and why. M: the EC was measured to answer
both commands, on the author's device or on a tester's. P: the Windows
power management configuration of the device uses the battery data and
the adapter rating, i.e. it expects the EC to answer. D: the Windows
driver package of the device contains the component that provides this
data to the configuration.

  Surface Book 3 (13.5", 15")                      M (15"), P, D
  Surface Laptop 3 (15", AMD)                      P
  Surface Laptop 4 (Intel; 15", AMD)               M (15" Intel), P, D
  Surface Laptop 5, 6                              P
  Surface Laptop Go 1, 3                           P
  Surface Laptop Go 2                              P, D
  Surface Laptop Studio 1                          P, D
  Surface Laptop Studio 2                          P
  Surface Pro 7+                                   M, P, D
  Surface Pro 8                                    M, P, D
  Surface Pro 9                                    M, P
  Surface Pro 10, Surface Pro 11 (Intel)           M (10), P, D
  Surface Pro 9 5G (ARM)                           P
  Surface Pro 11 (ARM)                             P, D

The 15" Intel Surface Laptop 4 has the ACPI ID MSHW0250 as well, which
the registry comment names for the 13" model.

Devices without the property, because the evidence above is missing
for them: Surface Laptop 3 (13", Intel), Surface Pro 7 and Surface Pro 12
(Intel). All other groups have no battery nodes. The property can be
added for more devices when someone measures them.

The analysis, the patch and this changelog were prepared with the help
of an AI coding assistant (Claude, Anthropic). I reviewed the change.

Link: https://github.com/linux-surface/surface-aggregator-module/issues/29
Signed-off-by: Lars Schellhas van Kisfeld <lars.schellhas-van-kisfeld@schellhasconsulting.de>
---
 .../platform/surface/surface_aggregator_registry.c | 121 ++++++++++++++++-----
 1 file changed, 93 insertions(+), 28 deletions(-)

diff --git a/drivers/platform/surface/surface_aggregator_registry.c b/drivers/platform/surface/surface_aggregator_registry.c
index 257047f43..8c1c313e6 100644
--- a/drivers/platform/surface/surface_aggregator_registry.c
+++ b/drivers/platform/surface/surface_aggregator_registry.c
@@ -52,6 +52,12 @@ static const struct software_node ssam_node_hub_base = {
 	.parent = &ssam_node_root,
 };
 
+/* Property of the battery and AC adapter devices of an EC with DPTF support. */
+static const struct property_entry ssam_node_has_dptf[] = {
+	PROPERTY_ENTRY_BOOL("has_dptf"),
+	{ }
+};
+
 /* AC adapter. */
 static const struct software_node ssam_node_bat_ac = {
 	.name = "ssam:01:02:01:01:01",
@@ -68,6 +74,25 @@ static const struct software_node ssam_node_bat_main = {
 static const struct software_node ssam_node_bat_sb3base = {
 	.name = "ssam:01:02:02:01:00",
 	.parent = &ssam_node_hub_base,
+	.properties = ssam_node_has_dptf,
+};
+
+/*
+ * AC adapter and primary battery of devices whose EC answers the DPTF
+ * requests (battery data, adapter rating). Sending these requests to an EC
+ * that does not support them runs into a timeout, so the drivers only send
+ * them if the device has the "has_dptf" property.
+ */
+static const struct software_node ssam_node_bat_ac_dptf = {
+	.name = "ssam:01:02:01:01:01",
+	.parent = &ssam_node_root,
+	.properties = ssam_node_has_dptf,
+};
+
+static const struct software_node ssam_node_bat_main_dptf = {
+	.name = "ssam:01:02:01:01:00",
+	.parent = &ssam_node_root,
+	.properties = ssam_node_has_dptf,
 };
 
 /* Platform profile / performance-mode device without a fan. */
@@ -255,8 +280,8 @@ static const struct software_node *ssam_node_group_gen5[] = {
 static const struct software_node *ssam_node_group_sb3[] = {
 	&ssam_node_root,
 	&ssam_node_hub_base,
-	&ssam_node_bat_ac,
-	&ssam_node_bat_main,
+	&ssam_node_bat_ac_dptf,
+	&ssam_node_bat_main_dptf,
 	&ssam_node_bat_sb3base,
 	&ssam_node_tmp_perf_profile,
 	&ssam_node_tmp_sensors,
@@ -278,8 +303,8 @@ static const struct software_node *ssam_node_group_sb3[] = {
 static const struct software_node *ssam_node_group_sb3_15in[] = {
 	&ssam_node_root,
 	&ssam_node_hub_base,
-	&ssam_node_bat_ac,
-	&ssam_node_bat_main,
+	&ssam_node_bat_ac_dptf,
+	&ssam_node_bat_main_dptf,
 	&ssam_node_bat_sb3base,
 	&ssam_node_tmp_perf_profile,
 	&ssam_node_tmp_sensors,
@@ -295,7 +320,7 @@ static const struct software_node *ssam_node_group_sb3_15in[] = {
 	NULL,
 };
 
-/* Devices for Surface Laptop 3 and 4. */
+/* Devices for Surface Laptop 3 (13", Intel), without DPTF. */
 static const struct software_node *ssam_node_group_sl3[] = {
 	&ssam_node_root,
 	&ssam_node_bat_ac,
@@ -307,11 +332,23 @@ static const struct software_node *ssam_node_group_sl3[] = {
 	NULL,
 };
 
+/* Devices for Surface Laptop 3 (15", AMD) and 4 (13", Intel; 15", AMD), with DPTF. */
+static const struct software_node *ssam_node_group_sl3_dptf[] = {
+	&ssam_node_root,
+	&ssam_node_bat_ac_dptf,
+	&ssam_node_bat_main_dptf,
+	&ssam_node_tmp_perf_profile,
+	&ssam_node_hid_main_keyboard,
+	&ssam_node_hid_main_touchpad,
+	&ssam_node_hid_main_iid5,
+	NULL,
+};
+
 /* Devices for Surface Laptop 5. */
 static const struct software_node *ssam_node_group_sl5[] = {
 	&ssam_node_root,
-	&ssam_node_bat_ac,
-	&ssam_node_bat_main,
+	&ssam_node_bat_ac_dptf,
+	&ssam_node_bat_main_dptf,
 	&ssam_node_tmp_perf_profile_with_fan,
 	&ssam_node_tmp_sensors,
 	&ssam_node_fan_speed,
@@ -325,8 +362,8 @@ static const struct software_node *ssam_node_group_sl5[] = {
 /* Devices for Surface Laptop 6. */
 static const struct software_node *ssam_node_group_sl6[] = {
 	&ssam_node_root,
-	&ssam_node_bat_ac,
-	&ssam_node_bat_main,
+	&ssam_node_bat_ac_dptf,
+	&ssam_node_bat_main_dptf,
 	&ssam_node_tmp_perf_profile_with_fan,
 	&ssam_node_tmp_sensors,
 	&ssam_node_fan_speed,
@@ -351,8 +388,8 @@ static const struct software_node *ssam_node_group_sl7[] = {
 /* Devices for Surface Laptop Studio 1. */
 static const struct software_node *ssam_node_group_sls1[] = {
 	&ssam_node_root,
-	&ssam_node_bat_ac,
-	&ssam_node_bat_main,
+	&ssam_node_bat_ac_dptf,
+	&ssam_node_bat_main_dptf,
 	&ssam_node_tmp_perf_profile,
 	&ssam_node_pos_tablet_switch,
 	&ssam_node_hid_sam_keyboard,
@@ -367,8 +404,8 @@ static const struct software_node *ssam_node_group_sls1[] = {
 /* Devices for Surface Laptop Studio 2. */
 static const struct software_node *ssam_node_group_sls2[] = {
 	&ssam_node_root,
-	&ssam_node_bat_ac,
-	&ssam_node_bat_main,
+	&ssam_node_bat_ac_dptf,
+	&ssam_node_bat_main_dptf,
 	&ssam_node_tmp_perf_profile_with_fan,
 	&ssam_node_tmp_sensors,
 	&ssam_node_fan_speed,
@@ -383,13 +420,13 @@ static const struct software_node *ssam_node_group_sls2[] = {
 /* Devices for Surface Laptop Go. */
 static const struct software_node *ssam_node_group_slg1[] = {
 	&ssam_node_root,
-	&ssam_node_bat_ac,
-	&ssam_node_bat_main,
+	&ssam_node_bat_ac_dptf,
+	&ssam_node_bat_main_dptf,
 	&ssam_node_tmp_perf_profile,
 	NULL,
 };
 
-/* Devices for Surface Pro 7 and Surface Pro 7+. */
+/* Devices for Surface Pro 7, without DPTF. */
 static const struct software_node *ssam_node_group_sp7[] = {
 	&ssam_node_root,
 	&ssam_node_bat_ac,
@@ -398,12 +435,21 @@ static const struct software_node *ssam_node_group_sp7[] = {
 	NULL,
 };
 
+/* Devices for Surface Pro 7+, with DPTF. */
+static const struct software_node *ssam_node_group_sp7_dptf[] = {
+	&ssam_node_root,
+	&ssam_node_bat_ac_dptf,
+	&ssam_node_bat_main_dptf,
+	&ssam_node_tmp_perf_profile,
+	NULL,
+};
+
 /* Devices for Surface Pro 8 */
 static const struct software_node *ssam_node_group_sp8[] = {
 	&ssam_node_root,
 	&ssam_node_hub_kip,
-	&ssam_node_bat_ac,
-	&ssam_node_bat_main,
+	&ssam_node_bat_ac_dptf,
+	&ssam_node_bat_main_dptf,
 	&ssam_node_tmp_perf_profile,
 	&ssam_node_tmp_sensors,
 	&ssam_node_fan_speed,
@@ -421,8 +467,8 @@ static const struct software_node *ssam_node_group_sp8[] = {
 static const struct software_node *ssam_node_group_sp9[] = {
 	&ssam_node_root,
 	&ssam_node_hub_kip,
-	&ssam_node_bat_ac,
-	&ssam_node_bat_main,
+	&ssam_node_bat_ac_dptf,
+	&ssam_node_bat_main_dptf,
 	&ssam_node_tmp_perf_profile_with_fan,
 	&ssam_node_tmp_sensors,
 	&ssam_node_fan_speed,
@@ -440,8 +486,8 @@ static const struct software_node *ssam_node_group_sp9[] = {
 static const struct software_node *ssam_node_group_sp9_5g[] = {
 	&ssam_node_root,
 	&ssam_node_hub_kip,
-	&ssam_node_bat_ac,
-	&ssam_node_bat_main,
+	&ssam_node_bat_ac_dptf,
+	&ssam_node_bat_main_dptf,
 	&ssam_node_tmp_sensors,
 	&ssam_node_hid_kip_keyboard,
 	&ssam_node_hid_kip_penstash,
@@ -456,8 +502,8 @@ static const struct software_node *ssam_node_group_sp9_5g[] = {
 static const struct software_node *ssam_node_group_sp11[] = {
 	&ssam_node_root,
 	&ssam_node_hub_kip,
-	&ssam_node_bat_ac,
-	&ssam_node_bat_main,
+	&ssam_node_bat_ac_dptf,
+	&ssam_node_bat_main_dptf,
 	&ssam_node_tmp_perf_profile_with_fan,
 	&ssam_node_tmp_sensors,
 	&ssam_node_fan_speed,
@@ -482,6 +528,25 @@ static const struct software_node *ssam_node_group_sp12in[] = {
 	NULL,
 };
 
+/* Devices for Surface Pro 12 (Intel/x86), without DPTF. */
+static const struct software_node *ssam_node_group_sp12[] = {
+	&ssam_node_root,
+	&ssam_node_hub_kip,
+	&ssam_node_bat_ac,
+	&ssam_node_bat_main,
+	&ssam_node_tmp_perf_profile_with_fan,
+	&ssam_node_tmp_sensors,
+	&ssam_node_fan_speed,
+	&ssam_node_pos_tablet_switch,
+	&ssam_node_hid_kip_keyboard,
+	&ssam_node_hid_kip_penstash,
+	&ssam_node_hid_kip_touchpad,
+	&ssam_node_hid_kip_fwupd,
+	&ssam_node_hid_sam_sensors,
+	&ssam_node_hid_sam_ucm_ucsi,
+	NULL,
+};
+
 /* -- SSAM platform/meta-hub driver. ---------------------------------------- */
 
 static const struct acpi_device_id ssam_platform_hub_acpi_match[] = {
@@ -495,7 +560,7 @@ static const struct acpi_device_id ssam_platform_hub_acpi_match[] = {
 	{ "MSHW0116", (unsigned long)ssam_node_group_sp7 },
 
 	/* Surface Pro 7+ */
-	{ "MSHW0119", (unsigned long)ssam_node_group_sp7 },
+	{ "MSHW0119", (unsigned long)ssam_node_group_sp7_dptf },
 
 	/* Surface Pro 8 */
 	{ "MSHW0263", (unsigned long)ssam_node_group_sp8 },
@@ -510,7 +575,7 @@ static const struct acpi_device_id ssam_platform_hub_acpi_match[] = {
 	{ "MSHW0583", (unsigned long)ssam_node_group_sp9 },
 
 	/* Surface Pro 12 (Intel) */
-	{ "MSHW0743", (unsigned long)ssam_node_group_sp9 },
+	{ "MSHW0743", (unsigned long)ssam_node_group_sp12 },
 
 	/* Surface Book 2 */
 	{ "MSHW0107", (unsigned long)ssam_node_group_gen5 },
@@ -528,10 +593,10 @@ static const struct acpi_device_id ssam_platform_hub_acpi_match[] = {
 	{ "MSHW0114", (unsigned long)ssam_node_group_sl3 },
 
 	/* Surface Laptop 3 (15", AMD) and 4 (15", AMD) */
-	{ "MSHW0110", (unsigned long)ssam_node_group_sl3 },
+	{ "MSHW0110", (unsigned long)ssam_node_group_sl3_dptf },
 
 	/* Surface Laptop 4 (13", Intel) */
-	{ "MSHW0250", (unsigned long)ssam_node_group_sl3 },
+	{ "MSHW0250", (unsigned long)ssam_node_group_sl3_dptf },
 
 	/* Surface Laptop 5 */
 	{ "MSHW0350", (unsigned long)ssam_node_group_sl5 },

-- 
2.43.0

