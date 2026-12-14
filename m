From: Lars Schellhas van Kisfeld <lars.schellhas-van-kisfeld@schellhasconsulting.de>
Date: Mon, 14 Dec 2026 09:11:51 +0100
Subject: [PATCH v2 1/8] platform/surface: aggregator_registry: Add thermal
 sensors for Surface Book 3
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-surface-sb3-dptf-v2-1-7d845d21032c@schellhasconsulting.de>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797235919; l=1751;
 i=lars.schellhas-van-kisfeld@schellhasconsulting.de; s=20261207;
 h=from:subject:message-id; bh=Ar8QCRlfmcQEjpJlSr1VM77ye+aRzE7hpuW8bbQJaHY=;
 b=o0z3nCgyotieVd/BL85m5XlJRdERFdJLxAanQM5tqfkdY0KYGl9AZQ/NyvZlKpMIR5E+EYrQG
 tXMamT3OKUEDqz+IYaWrgSJueFFrR5bnbc/C2PIsULnl7ScWz742Qel
X-Developer-Key: i=lars.schellhas-van-kisfeld@schellhasconsulting.de;
 a=ed25519; pk=mSRCyYurZdwIu/eF39qDn4p3VlBLoMsUxko24cXSMck=
X-Endpoint-Received: by B4 Relay for lars.schellhas-van-kisfeld@schellhasconsulting.de/20261207 with auth_id=1782
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Surface Book 3 EC provides the same thermal sensor interface (TMP,
function 2) as the newer devices that already list it, but the Surface
Book 3 node group does not include it. Add the node so that surface_temp
can bind.

Tested on a Surface Book 3 (15", i7-1065G7) by registering the same node
from an out-of-tree module: surface_temp exposes the nine EC sensors
(I_RTS1 to I_RTS8 and I_VTS1, names reported by the EC). The values
match the raw EC readings obtained through the SSAM cdev.

The 13.5" Surface Book 3 has the same ACPI ID (MSHW0117) and therefore
gets the same node. It has not been tested. Its Windows power management
configuration reads sensors 5 and 9 of this set.

The analysis, the out-of-tree test module and this changelog were
prepared with the help of an AI coding assistant (Claude, Anthropic).
I reviewed the change and tested it on the device as described above.

Link: https://github.com/linux-surface/kernel/issues/117
Signed-off-by: Lars Schellhas van Kisfeld <lars.schellhas-van-kisfeld@schellhasconsulting.de>
---
 drivers/platform/surface/surface_aggregator_registry.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/drivers/platform/surface/surface_aggregator_registry.c b/drivers/platform/surface/surface_aggregator_registry.c
index 088bfc4bd..606615047 100644
--- a/drivers/platform/surface/surface_aggregator_registry.c
+++ b/drivers/platform/surface/surface_aggregator_registry.c
@@ -241,6 +241,7 @@ static const struct software_node *ssam_node_group_sb3[] = {
 	&ssam_node_bat_main,
 	&ssam_node_bat_sb3base,
 	&ssam_node_tmp_perf_profile,
+	&ssam_node_tmp_sensors,
 	&ssam_node_bas_dtx,
 	&ssam_node_hid_base_keyboard,
 	&ssam_node_hid_base_touchpad,

-- 
2.43.0

