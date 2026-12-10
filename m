From: Santiago Dogil <santiago.dogil@gmail.com>
Date: Thu, 10 Dec 2026 13:29:13 -0300
Subject: [PATCH] media: ipu-bridge: Add upside-down sensor DMI quirk for
 Samsung 940XFG
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-ipu-bridge-940xfg-v1-1-ba1d13853bf7@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMSwqAIBSF4a3EHSeoRa+tRIPUa90GFZoRhHvPa
 vhxOP8NHh2hhy67weFJnrY1QeQZ6HlcJ2RkkkFyWQkpOKM9MOXIpKUt+WUn1oyGo7KywLaG9Ns
 dWrq+Zj/89kEtqI83BDE+85ribnUAAAA=
X-Change-ID: 20261210-ipu-bridge-940xfg-8ad0ebf23e97
To: Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Dan Scally <dan.scally@ideasonboard.com>, Hans de Goede <hansg@kernel.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: linux-media@vger.kernel.org, Santiago Dogil <santiago.dogil@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796920157; l=1943;
 i=santiago.dogil@gmail.com; s=20261210; h=from:subject:message-id;
 bh=6QNwUbVBmy1q4NmMxjWqAh9jRVOXoPPgBXCevph86bc=;
 b=Ua6zK5/qM9CJHDQF4PJmmwnWMkqX9lJhRi3gyQd5u5rAHjrEc+xctkKCkupLjiLOA5Aua2mDW
 VQIYn47g4yVCpbNNqLEc56tFmlexjYckp4nWRz1HLlvBrGCHxr7SbY9
X-Developer-Key: i=santiago.dogil@gmail.com; a=ed25519;
 pk=NnpZ5oCWG1eyZRgV3QkUqQH9sHE/lCdAwoQGBXb7xcc=
X-Endpoint-Received: by B4 Relay for santiago.dogil@gmail.com/20261210 with auth_id=1827
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Samsung Galaxy Book3 Pro 14 (DMI product name 940XFG) has its OV02C10
sensor mounted upside-down, like the 16" Galaxy Book3 Pro (960XFG) and the
Galaxy Book3 Ultra (960XFH) which are already listed. Its SSDB reports a
rotation of 0 (degree 0), so add the model to
upside_down_sensor_dmi_ids[].

Tested on a 940XFG with v7.3.7 and ipu-bridge built with this entry: the
sensor reports V4L2_CID_CAMERA_SENSOR_ROTATION = 180 instead of 0 and
libcamera shows the image upright.

On this model the sensor is fed a 26 MHz clock, which the mainline ov02c10
driver does not accept yet, so the test used an out-of-tree ov02c10. That
support is under review in "[PATCH v4 0/5] media: ov02c10: get_selection
and 26 MHz clock support"; this entry does not depend on it.

The patch and this changelog were prepared with the help of an AI
assistant (Claude Code), which also ran the test above on my machine. I
have reviewed both.

Signed-off-by: Santiago Dogil <santiago.dogil@gmail.com>
---
Single patch; see the commit message.
---
 drivers/media/pci/intel/ipu-bridge.c | 8 ++++++++
 1 file changed, 8 insertions(+)

diff --git a/drivers/media/pci/intel/ipu-bridge.c b/drivers/media/pci/intel/ipu-bridge.c
index 3739c4a2a..76cc048cd 100644
--- a/drivers/media/pci/intel/ipu-bridge.c
+++ b/drivers/media/pci/intel/ipu-bridge.c
@@ -254,6 +254,14 @@ static const struct dmi_system_id upside_down_sensor_dmi_ids[] = {
 		},
 		.driver_data = "OVTI02C1",
 	},
+	{
+		/* Samsung Galaxy Book3 Pro 14 */
+		.matches = {
+			DMI_EXACT_MATCH(DMI_SYS_VENDOR, "SAMSUNG ELECTRONICS CO., LTD."),
+			DMI_EXACT_MATCH(DMI_PRODUCT_NAME, "940XFG"),
+		},
+		.driver_data = "OVTI02C1",
+	},
 	{
 		/* Samsung Galaxy Book3 Pro */
 		.matches = {

---
base-commit: 07aa4b02beee4a457f4d96b3a26d1a51faa2538f
change-id: 20261210-ipu-bridge-940xfg-8ad0ebf23e97

Best regards,
--  
Santiago Dogil <santiago.dogil@gmail.com>

