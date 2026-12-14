From: Lars Schellhas van Kisfeld <lars.schellhas-van-kisfeld@schellhasconsulting.de>
Date: Mon, 14 Dec 2026 09:11:53 +0100
Subject: [PATCH v2 3/8] platform/surface: aggregator_registry: Add base
 thermal sensors for Surface Book 3
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-surface-sb3-dptf-v2-3-7d845d21032c@schellhasconsulting.de>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797235919; l=2299;
 i=lars.schellhas-van-kisfeld@schellhasconsulting.de; s=20261207;
 h=from:subject:message-id; bh=JupYrAal7knWx9EgCi3PIOR/tHJidD/ITHGikygHlIw=;
 b=e2HR6OlTSsyn4UwxjfOifpY+6TPh5uigw6R+ra9lBFBPPn7FREJueAV2cUIxHyrG0AcmPoBDC
 vrhSMdE7bC2AlY2axHc+fwESrCjpfrwU4d7a3poxwbb0I4mGk0azuo7
X-Developer-Key: i=lars.schellhas-van-kisfeld@schellhasconsulting.de;
 a=ed25519; pk=mSRCyYurZdwIu/eF39qDn4p3VlBLoMsUxko24cXSMck=
X-Endpoint-Received: by B4 Relay for lars.schellhas-van-kisfeld@schellhasconsulting.de/20261207 with auth_id=1782
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Surface Book 3 base provides a second set of thermal sensors on the
KIP target. Add the node below the base hub, like the other base
devices, so that it is removed when the clipboard is detached and added
again on attach, and so that surface_temp can bind to it.

On Windows, the skin temperature of the base (I_VTS1 on KIP) is the
input of the power management loop that limits the dGPU.

Tested on a Surface Book 3 (15", i7-1065G7) by registering the same node
below the base hub from an out-of-tree module, together with the
surface_temp match entry from the previous patch: a second
surface_thermal hwmon device appears with the nine base sensors. Both
hwmon devices report the same sensor names, as provided by the EC; they
can be told apart by their device path.

The analysis, the out-of-tree test module and this changelog were
prepared with the help of an AI coding assistant (Claude, Anthropic).
I reviewed the change and tested it on the device as described above.

Link: https://github.com/linux-surface/kernel/issues/117
Signed-off-by: Lars Schellhas van Kisfeld <lars.schellhas-van-kisfeld@schellhasconsulting.de>
---
 drivers/platform/surface/surface_aggregator_registry.c | 7 +++++++
 1 file changed, 7 insertions(+)

diff --git a/drivers/platform/surface/surface_aggregator_registry.c b/drivers/platform/surface/surface_aggregator_registry.c
index 606615047..9bfe40b8c 100644
--- a/drivers/platform/surface/surface_aggregator_registry.c
+++ b/drivers/platform/surface/surface_aggregator_registry.c
@@ -95,6 +95,12 @@ static const struct software_node ssam_node_tmp_sensors = {
 	.parent = &ssam_node_root,
 };
 
+/* Thermal sensors of the Surface Book 3 base (KIP). */
+static const struct software_node ssam_node_tmp_sensors_sb3base = {
+	.name = "ssam:01:03:02:00:02",
+	.parent = &ssam_node_hub_base,
+};
+
 /* Fan speed function. */
 static const struct software_node ssam_node_fan_speed = {
 	.name = "ssam:01:05:01:01:01",
@@ -242,6 +248,7 @@ static const struct software_node *ssam_node_group_sb3[] = {
 	&ssam_node_bat_sb3base,
 	&ssam_node_tmp_perf_profile,
 	&ssam_node_tmp_sensors,
+	&ssam_node_tmp_sensors_sb3base,
 	&ssam_node_bas_dtx,
 	&ssam_node_hid_base_keyboard,
 	&ssam_node_hid_base_touchpad,

-- 
2.43.0

