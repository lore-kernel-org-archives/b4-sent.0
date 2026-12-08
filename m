From: James Buck <jbuck2005@gmail.com>
Date: Tue, 08 Dec 2026 15:26:53 -0500
Subject: [PATCH RESEND 2/2] hwmon: (scmi) Keep sensors the platform cannot
 configure
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-scmi-cfg-v1-2-d5c3308f348d@gmail.com>
References: <20261208-scmi-cfg-v1-0-d5c3308f348d@gmail.com>
In-Reply-To: <20261208-scmi-cfg-v1-0-d5c3308f348d@gmail.com>
To: Sudeep Holla <sudeep.holla@kernel.org>, 
 Cristian Marussi <cristian.marussi@arm.com>, 
 Guenter Roeck <linux@roeck-us.net>
Cc: arm-scmi@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-hwmon@vger.kernel.org, linux-kernel@vger.kernel.org, 
 James Buck <jbuck2005+linux@gmail.com>, 
 Marek Vasut <marek.vasut@mailbox.org>, stable@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796761611; l=1954;
 i=jbuck2005@gmail.com; s=20261208; h=from:subject:message-id;
 bh=aZcFKkElt+sFzbigFyTRwo3ZkiF+i0FWE1U0hppUZRY=;
 b=i09W7IKS57Lz+whuqNGTnUDY3Eeh5FVbxioRhZhbtNgQGND3hy+dunAfREo4IKch434PM8p0j
 ANycRSAQHPQCyG2biR6bIawj0pKFSOFPJYXJxk7RfECUqMghGPqEsZL
X-Developer-Key: i=jbuck2005@gmail.com; a=ed25519;
 pk=LmNzr/W1tT/QVymgnQF1QVNS3MKhPSgg38UOQ0gYYGw=
X-Endpoint-Received: by B4 Relay for jbuck2005@gmail.com/20261208 with auth_id=1805
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: James Buck <jbuck2005+linux@gmail.com>

Since commit 72804d1631b3 ("hwmon: (scmi) Enable sensors to assure they
can be read") the driver enables every sensor with SENSOR_CONFIG_SET
and leaves out the ones where that fails. Since commit 68af85b730f9
("hwmon: (scmi) Configure sensors before exposing channels") that
covers the hwmon channels too, not only the thermal zones.

Platforms that do not implement SENSOR_CONFIG_SET fail the request for
every sensor, so they lose all of their hwmon channels and thermal
zones, although the sensors read fine. The CIX Sky1 firmware on my
Orange Pi 6 is one of them: every sensor logs "Error enabling sensor
... err=-2" and no scmi_sensors channel or thermal zone is left.

The SCMI sensor protocol now reports a missing SENSOR_CONFIG_SET as
-EOPNOTSUPP. Keep the sensor in that case: the agent cannot change its
state, so it stays as the platform set it up, as it did before the
driver started to enable sensors.

Fixes: 72804d1631b3 ("hwmon: (scmi) Enable sensors to assure they can be read")
Cc: Marek Vasut <marek.vasut@mailbox.org>
Cc: stable@vger.kernel.org
Signed-off-by: James Buck <jbuck2005+linux@gmail.com>
---
 drivers/hwmon/scmi-hwmon.c | 7 ++++++-
 1 file changed, 6 insertions(+), 1 deletion(-)

diff --git a/drivers/hwmon/scmi-hwmon.c b/drivers/hwmon/scmi-hwmon.c
index 91a63e92c..9762b296e 100644
--- a/drivers/hwmon/scmi-hwmon.c
+++ b/drivers/hwmon/scmi-hwmon.c
@@ -325,8 +325,13 @@ static int scmi_hwmon_probe(struct scmi_device *sdev)
 		case ENERGY:
 			type = scmi_types[sensor->type];
 			idx = --nr_count[type];
+			/*
+			 * Without SENSOR_CONFIG_SET the agent cannot change
+			 * the state of a sensor: keep it as the platform set
+			 * it up.
+			 */
 			ret = sensor_ops->config_set(ph, sensor->id, sensor_config);
-			if (ret) {
+			if (ret && ret != -EOPNOTSUPP) {
 				dev_err(dev, "Error enabling sensor %s. err=%d\n",
 					sensor->name, ret);
 				continue;

-- 
2.53.0

