From: Lars Schellhas van Kisfeld <lars.schellhas-van-kisfeld@schellhasconsulting.de>
Date: Mon, 14 Dec 2026 09:11:52 +0100
Subject: [PATCH v2 2/8] hwmon: surface_temp: Add support for the KIP
 thermal sensors
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-surface-sb3-dptf-v2-2-7d845d21032c@schellhasconsulting.de>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797235919; l=1559;
 i=lars.schellhas-van-kisfeld@schellhasconsulting.de; s=20261207;
 h=from:subject:message-id; bh=sOehWZebrmcMy1e89MMFyLP6E7ECrPueyArxWRQhlAM=;
 b=glElSJ0uyOmbdznVh9z8dGpvRyHVrTHiuSC+yM8zPbBvQudCLkikMx5YKw0WLwX9g3xuyd0bP
 Wozm42YCrxLAEdiJATU7UcNj+Mferzyw3qgMuuo1LZi8imrEayOkjxD
X-Developer-Key: i=lars.schellhas-van-kisfeld@schellhasconsulting.de;
 a=ed25519; pk=mSRCyYurZdwIu/eF39qDn4p3VlBLoMsUxko24cXSMck=
X-Endpoint-Received: by B4 Relay for lars.schellhas-van-kisfeld@schellhasconsulting.de/20261207 with auth_id=1782
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On the Surface Book 3, the base (keyboard and peripheral controller, KIP)
has its own set of thermal sensors behind the same TMP interface as the
ones on the main controller (SAM). Add a match entry for the KIP target
so that the driver can bind to such a node.

Devices only get a TMP node on the KIP target if the registry lists one
for them, so this does not change anything for other devices.

Tested on a Surface Book 3 (15", i7-1065G7) with the registry node from
the next patch, registered from an out-of-tree module: the driver binds
and exposes the nine base sensors (I_RTS1 to I_RTS8 and I_VTS1, names
reported by the EC).

The analysis, the out-of-tree test module and this changelog were
prepared with the help of an AI coding assistant (Claude, Anthropic).
I reviewed the change and tested it on the device as described above.

Link: https://github.com/linux-surface/kernel/issues/117
Signed-off-by: Lars Schellhas van Kisfeld <lars.schellhas-van-kisfeld@schellhasconsulting.de>
---
 drivers/hwmon/surface_temp.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/drivers/hwmon/surface_temp.c b/drivers/hwmon/surface_temp.c
index 8510bfa60..078c1adb2 100644
--- a/drivers/hwmon/surface_temp.c
+++ b/drivers/hwmon/surface_temp.c
@@ -216,6 +216,7 @@ static int ssam_temp_probe(struct ssam_device *sdev)
 
 static const struct ssam_device_id ssam_temp_match[] = {
 	{ SSAM_SDEV(TMP, SAM, 0x00, 0x02) },
+	{ SSAM_SDEV(TMP, KIP, 0x00, 0x02) },
 	{ },
 };
 MODULE_DEVICE_TABLE(ssam, ssam_temp_match);

-- 
2.43.0

