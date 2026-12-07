From: Lars Schellhas van Kisfeld <lars.schellhas-van-kisfeld@schellhasconsulting.de>
Date: Mon, 07 Dec 2026 16:22:10 +0100
Subject: [PATCH 4/8] hwmon: surface_fan: Add support for the KIP fans
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-surface-sb3-dptf-v1-4-491025abc4f8@schellhasconsulting.de>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796656965; l=1652;
 i=lars.schellhas-van-kisfeld@schellhasconsulting.de; s=20261207;
 h=from:subject:message-id; bh=oG1yeABeaFS5VdaHCRh5tHbX0bqHHJDCPAsKoZWn7Us=;
 b=X9hWF8sncpBsEwHudPyomxbn/YiEWe5P1nbZp/p3LMZDiLtKPcE4KZxahdWDn838yydhgvnCS
 x1P81SqQoNxAHvZVOgRaD/7AKha2vEsvZMCdL8D+mCf/iBxtqVYb0e8
X-Developer-Key: i=lars.schellhas-van-kisfeld@schellhasconsulting.de;
 a=ed25519; pk=mSRCyYurZdwIu/eF39qDn4p3VlBLoMsUxko24cXSMck=
X-Endpoint-Received: by B4 Relay for lars.schellhas-van-kisfeld@schellhasconsulting.de/20261207 with auth_id=1782
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Surface Book 3 base (keyboard and peripheral controller, KIP) has
two fans of its own, with the same FAN interface as the fan on the main
controller (SAM), on instances 1 and 2. Add match entries for them so
that the driver can bind to such nodes.

Devices only get FAN nodes on the KIP target if the registry lists them,
so this does not change anything for other devices.

Tested on a Surface Book 3 (15", i7-1065G7) with the registry nodes from
the next patch, registered from an out-of-tree module: the driver binds
to both base fans. They report 0 rpm at idle; under dGPU load, the raw
EC readings through the SSAM cdev showed both fans at about 2700 rpm
after roughly two minutes.

The analysis, the out-of-tree test module and this changelog were
prepared with the help of an AI coding assistant (Claude, Anthropic).
I reviewed the change and tested it on the device as described above.

Link: https://github.com/linux-surface/kernel/issues/117
Signed-off-by: Lars Schellhas van Kisfeld <lars.schellhas-van-kisfeld@schellhasconsulting.de>
---
 drivers/hwmon/surface_fan.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/drivers/hwmon/surface_fan.c b/drivers/hwmon/surface_fan.c
index aafb4ac92..5fb18ae6c 100644
--- a/drivers/hwmon/surface_fan.c
+++ b/drivers/hwmon/surface_fan.c
@@ -64,6 +64,8 @@ static int surface_fan_probe(struct ssam_device *sdev)
 
 static const struct ssam_device_id ssam_fan_match[] = {
 	{ SSAM_SDEV(FAN, SAM, 0x01, 0x01) },
+	{ SSAM_SDEV(FAN, KIP, 0x01, 0x01) },
+	{ SSAM_SDEV(FAN, KIP, 0x02, 0x01) },
 	{},
 };
 MODULE_DEVICE_TABLE(ssam, ssam_fan_match);

-- 
2.43.0

