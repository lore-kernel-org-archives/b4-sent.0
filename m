From: Jie Zhu <jiezhu@uchicago.edu>
Date: Mon, 21 Dec 2026 23:31:59 -0600
Subject: [PATCH] media: ipu-bridge: Add upside-down quirk for Dell XPS 14
 DA14260
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-ipu-bridge-xps14-da14260-v1-1-9f10a89ed7f6@uchicago.edu>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDMBCF4avIrDvgDGkkvUrpQpNpHRcaMlUE8
 e5N2+XH4/0HmBQVg1tzQJFNTZe5gi4NxLGfX4KaqoFb9sRMqHnFoWiqy56NHKaeHPsWKVzZRxd
 8kA7qPRd56v5L3x9/2zpMEt/fHpznB94nP5x8AAAA
X-Change-ID: 20261221-ipu-bridge-xps14-da14260-19526c4969e7
To: Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Dan Scally <dan.scally@ideasonboard.com>, Hans de Goede <hansg@kernel.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: linux-media@vger.kernel.org, stable@vger.kernel.org, 
 Jie Zhu <jiezhu@uchicago.edu>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797917518; l=1712;
 i=jiezhu@uchicago.edu; s=20261222; h=from:subject:message-id;
 bh=zmzQCMIody/E/MumSr/6Npg7xYAVn6Y9GnHQTTjX9hg=;
 b=DaRH7hIMBwq2DhmR5kzlNmRoPDfRzOCkVcBLylKPZunY0PKG0wPQbA72DB8GOpm4QY3Rxchcp
 m3vZcA8OkbCC5pRXecVhhCqhSc6nex8c/uLEKrmq2BWxd35zkfHHn3s
X-Developer-Key: i=jiezhu@uchicago.edu; a=ed25519;
 pk=V1+rwC/7ELE2PZ1776DQ2PDPW+wyeRcAqS/ys+gHLKY=
X-Endpoint-Received: by B4 Relay for jiezhu@uchicago.edu/20261222 with auth_id=1958
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Dell XPS 14 DA14260 (Panther Lake, IPU7 + Intel CVS) has its OV08X40
front sensor mounted upside down, but reports a rotation of 0 in its
SSDB, so without a DMI quirk the image is presented upside down. Its
sibling, the Dell Pro 14 Premium PA14260, got the same quirk in
commit 010009ac5ad3 ("media: ipu-bridge: Add upside-down quirk for Dell
Pro 14 Premium PA14260").

Add a DMI quirk entry for this model so that a rotation of 180 degrees
is reported for its OVTI08F4 sensor.

Tested on the affected machine: with the quirk applied,
camera_sensor_rotation reads 180 and the captured image is the right
way up.

Cc: stable@vger.kernel.org
Signed-off-by: Jie Zhu <jiezhu@uchicago.edu>
---
media: ipu-bridge: Add upside-down quirk for Dell XPS 14 DA14260
---
 drivers/media/pci/intel/ipu-bridge.c | 7 +++++++
 1 file changed, 7 insertions(+)

diff --git a/drivers/media/pci/intel/ipu-bridge.c b/drivers/media/pci/intel/ipu-bridge.c
index 3739c4a2a8..4f16f138f2 100644
--- a/drivers/media/pci/intel/ipu-bridge.c
+++ b/drivers/media/pci/intel/ipu-bridge.c
@@ -191,6 +191,13 @@ static const struct dmi_system_id upside_down_sensor_dmi_ids[] = {
 		},
 		.driver_data = "OVTI02C1",
 	},
+	{
+		.matches = {
+			DMI_EXACT_MATCH(DMI_SYS_VENDOR, "Dell Inc."),
+			DMI_EXACT_MATCH(DMI_PRODUCT_NAME, "XPS 14 DA14260"),
+		},
+		.driver_data = "OVTI08F4",
+	},
 	/*
 	 * The first four characters of DMI_BOARD_NAME identify the Lenovo
 	 * machine type/model. For example, a DMI_BOARD_NAME starting with

---
base-commit: c912c0c963de8cfd561de2f7711a06eb3a623f6c
change-id: 20261221-ipu-bridge-xps14-da14260-19526c4969e7

Best regards,
--  
Jie Zhu <jiezhu@uchicago.edu>

