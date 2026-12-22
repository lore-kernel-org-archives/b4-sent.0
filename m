From: Vincent Lemaire <vincent@sshmoi.com>
Date: Tue, 22 Dec 2026 16:04:36 +0100
Subject: [PATCH] platform/x86: int3472: Add MSI Prestige 13 AI+ Ukiyoe
 Edition
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-ukiyoe-v1-1-1af40dec965d@sshmoi.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMQQrCQAxFr1KyNtCJVsSriIvJGG2sTCVpRSm9u
 zO6fI/3/wIupuJwbBYweanrmAuETQOpj/kmqJfCQC3tAxHhPOhnFGxDSFuOfOi6HZT4aXLV9+/
 odP6zz3yXNNV1LTi6IFvMqa9qEMvywGphXb9wI9TjiAAAAA==
X-Change-ID: 20261222-ukiyoe-011c3bab8554
To: Daniel Scally <dan.scally@ideasonboard.com>, 
 Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>
Cc: linux-media@vger.kernel.org, platform-driver-x86@vger.kernel.org, 
 Vincent Lemaire <vincent@sshmoi.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797951908; l=2036;
 i=vincent@sshmoi.com; s=ukiyoe; h=from:subject:message-id;
 bh=TTURPKJrqropOvBaq+mS+ANsPoT6YRKDp3iqbfKJegU=;
 b=wiYWqjGu8UDMbsAHOpEktKhqyKCMzlv50XjB0O0W6dXPQoT+lLoiKougREJ3PCPyYq6MjH+gG
 5Cjm761q1WxBNTof/qoy26LmBDWnm5q/yICDFHChxFZ26KNl4ozPs9v
X-Developer-Key: i=vincent@sshmoi.com; a=ed25519;
 pk=DjTiHMcBm7T8dRC0sy455a3IpSkwWrqiHgK1s88Laqc=
X-Endpoint-Received: by B4 Relay for vincent@sshmoi.com/ukiyoe with auth_id=1966
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MSI Prestige 13 AI+ Ukiyoe Edition A2VMG uses the same MS-13Q3
board and OV5675 camera as the Prestige 13 AI+ Evo A2VMG. Its DMI
product name differs, so the existing exact match misses it and the
TPS68470 driver fails to probe i2c-INT3472:06 with -ENODEV.

Add an exact match for the Ukiyoe Edition and reuse the Evo board
data. With this entry the OV5675 binds to the IPU7 and the front
camera streams video on the Ukiyoe Edition.

Signed-off-by: Vincent Lemaire <vincent@sshmoi.com>
---
Tested on an MS-13Q3 running Arch Linux 7.3.9. The original driver
reported "No board-data found for this model". With the new entry,
cam -l lists the front camera and live video works.

I used an AI coding assistant to compare the logs and DMI strings with
the driver, draft the table entry and patch description, and check the
build. I verified live video on the laptop.
---
 drivers/platform/x86/intel/int3472/tps68470_board_data.c | 8 ++++++++
 1 file changed, 8 insertions(+)

diff --git a/drivers/platform/x86/intel/int3472/tps68470_board_data.c b/drivers/platform/x86/intel/int3472/tps68470_board_data.c
index 9009473..3710b48 100644
--- a/drivers/platform/x86/intel/int3472/tps68470_board_data.c
+++ b/drivers/platform/x86/intel/int3472/tps68470_board_data.c
@@ -654,6 +654,14 @@ static const struct dmi_system_id int3472_tps68470_board_data_table[] = {
 		},
 		.driver_data = (void *)&msi_prestige_ai_evo_tps68470_board_data,
 	},
+	{
+		.matches = {
+			DMI_EXACT_MATCH(DMI_SYS_VENDOR, "Micro-Star International Co., Ltd."),
+			DMI_EXACT_MATCH(DMI_PRODUCT_NAME, "Prestige 13 AI+ Ukiyoe Edition A2VMG"),
+			DMI_EXACT_MATCH(DMI_BOARD_NAME, "MS-13Q3"),
+		},
+		.driver_data = (void *)&msi_prestige_ai_evo_tps68470_board_data,
+	},
 	{
 		.matches = {
 			DMI_EXACT_MATCH(DMI_SYS_VENDOR, "Micro-Star International Co., Ltd."),

---
base-commit: c912c0c963de8cfd561de2f7711a06eb3a623f6c
change-id: 20261222-ukiyoe-011c3bab8554

Best regards,
--  
Vincent Lemaire <vincent@sshmoi.com>

