From: Lars Schellhas van Kisfeld <lars.schellhas-van-kisfeld@schellhasconsulting.de>
Date: Mon, 14 Dec 2026 09:11:55 +0100
Subject: [PATCH v2 5/8] platform/surface: aggregator_registry: Add fans for
 Surface Book 3 (15")
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-surface-sb3-dptf-v2-5-7d845d21032c@schellhasconsulting.de>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797235919; l=5189;
 i=lars.schellhas-van-kisfeld@schellhasconsulting.de; s=20261207;
 h=from:subject:message-id; bh=oI5RPwvMwfkI0/1aKSUGGBLjaQlizRT6OJW3Ax71l8U=;
 b=fkr8Y1q25u98ufzWKegXgNLVihrriADhGq8IfBPcLWUZ408mTOWT0uBULXTpc691vAKcND8zA
 JC/J2YqCEkeCHs2PGjk9S1WinJIuAL9rfIiDDro946xOTnyo2pmX6AW
X-Developer-Key: i=lars.schellhas-van-kisfeld@schellhasconsulting.de;
 a=ed25519; pk=mSRCyYurZdwIu/eF39qDn4p3VlBLoMsUxko24cXSMck=
X-Endpoint-Received: by B4 Relay for lars.schellhas-van-kisfeld@schellhasconsulting.de/20261207 with auth_id=1782
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The 15" Surface Book 3 has three fans: one on the main controller (SAM,
FAN instance 1) and two in the base (KIP, instances 1 and 2), which start
up under dGPU load. Add their fan speed nodes so that surface_fan can
bind to them, the base fans below the base hub like the other base
devices.

The 13.5" model has the same ACPI ID (MSHW0117), and its fans are not
known. The EC does not answer the fan speed request for a fan that does
not exist: on the 15" model, requests for the instances that do not
exist (SAM 2 and 3, KIP 3 and 4) were never answered and ran into the
3 s request timeout, while the existing fans answer within a few
milliseconds. A node for a missing fan would therefore stall every read
of its fan1_input for 3 s and occupy one of the controller's pending
request slots meanwhile. So add the fan nodes in a separate group that
is selected by the DMI product SKU of the 15" model (Surface_Book_3_1899)
and keep the other group for all other models.

The fan maximum already follows the platform profile on this device
(about 6000 to 8000 rpm from low-power to performance), so keep the
platform profile node without the has_fan property.

Tested on a Surface Book 3 (15", i7-1065G7) by registering the same
nodes from an out-of-tree module, together with the surface_fan match
entries from the previous patch: three surface_fan hwmon devices appear.
The DMI table was checked on the same device with a test module: it
matches there, and the same table with the 13.5" SKU
(Surface_Book_3_1900) does not. The registry with this patch has not
been run.

The analysis, the out-of-tree test module and this changelog were
prepared with the help of an AI coding assistant (Claude, Anthropic).
I reviewed the change and tested it on the device as described above.

Link: https://github.com/linux-surface/kernel/issues/117
Signed-off-by: Lars Schellhas van Kisfeld <lars.schellhas-van-kisfeld@schellhasconsulting.de>
---
 .../platform/surface/surface_aggregator_registry.c | 52 ++++++++++++++++++++++
 1 file changed, 52 insertions(+)

diff --git a/drivers/platform/surface/surface_aggregator_registry.c b/drivers/platform/surface/surface_aggregator_registry.c
index 9bfe40b8c..257047f43 100644
--- a/drivers/platform/surface/surface_aggregator_registry.c
+++ b/drivers/platform/surface/surface_aggregator_registry.c
@@ -10,6 +10,7 @@
  */
 
 #include <linux/acpi.h>
+#include <linux/dmi.h>
 #include <linux/kernel.h>
 #include <linux/module.h>
 #include <linux/of.h>
@@ -107,6 +108,17 @@ static const struct software_node ssam_node_fan_speed = {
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
@@ -257,6 +269,32 @@ static const struct software_node *ssam_node_group_sb3[] = {
 	NULL,
 };
 
+/*
+ * Devices for Surface Book 3 (15"), selected by DMI: the devices of the
+ * Surface Book 3 group and the fans. The EC does not answer the fan speed
+ * request for a fan that does not exist, and the 13.5" model shares the ACPI
+ * ID, so only the model whose fans are known gets the fan nodes.
+ */
+static const struct software_node *ssam_node_group_sb3_15in[] = {
+	&ssam_node_root,
+	&ssam_node_hub_base,
+	&ssam_node_bat_ac,
+	&ssam_node_bat_main,
+	&ssam_node_bat_sb3base,
+	&ssam_node_tmp_perf_profile,
+	&ssam_node_tmp_sensors,
+	&ssam_node_tmp_sensors_sb3base,
+	&ssam_node_fan_speed,
+	&ssam_node_fan_speed_sb3base_1,
+	&ssam_node_fan_speed_sb3base_2,
+	&ssam_node_bas_dtx,
+	&ssam_node_hid_base_keyboard,
+	&ssam_node_hid_base_touchpad,
+	&ssam_node_hid_base_iid5,
+	&ssam_node_hid_base_iid6,
+	NULL,
+};
+
 /* Devices for Surface Laptop 3 and 4. */
 static const struct software_node *ssam_node_group_sl3[] = {
 	&ssam_node_root,
@@ -535,6 +573,17 @@ static const struct of_device_id ssam_platform_hub_of_match[] __maybe_unused = {
 	{ },
 };
 
+/* Surface Book 3 (15"), see ssam_node_group_sb3_15in. */
+static const struct dmi_system_id ssam_platform_hub_sb3_15in_dmi[] = {
+	{
+		.matches = {
+			DMI_EXACT_MATCH(DMI_SYS_VENDOR, "Microsoft Corporation"),
+			DMI_EXACT_MATCH(DMI_PRODUCT_SKU, "Surface_Book_3_1899"),
+		},
+	},
+	{ }
+};
+
 static int ssam_platform_hub_probe(struct platform_device *pdev)
 {
 	const struct software_node **nodes;
@@ -549,6 +598,9 @@ static int ssam_platform_hub_probe(struct platform_device *pdev)
 			return -ENODEV;
 	}
 
+	if (nodes == ssam_node_group_sb3 && dmi_check_system(ssam_platform_hub_sb3_15in_dmi))
+		nodes = ssam_node_group_sb3_15in;
+
 	/*
 	 * As we're adding the SSAM client devices as children under this device
 	 * and not the SSAM controller, we need to add a device link to the

-- 
2.43.0

