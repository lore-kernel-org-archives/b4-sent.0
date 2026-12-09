From: James Buck <jbuck2005@gmail.com>
Date: Wed, 09 Dec 2026 08:50:38 -0500
Subject: [PATCH v2] firmware: arm_scmi: sensors: Reject SENSOR_CONFIG_SET
 before protocol v2.0
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-scmi-cfg-v2-v2-1-f753098854c3@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyjHQUlJIzE
 vPSU3UzU4B8JSMDIzNDIwNL3eLk3Ezd5LR03TIjXUvDZFODNFMzs2SLZCWgjoKi1LTMCrBp0bG
 1tQBk+dGpXQAAAA==
X-Change-ID: 20261209-scmi-cfg-v2-91c50f566c8c
To: Sudeep Holla <sudeep.holla@kernel.org>, 
 Cristian Marussi <cristian.marussi@arm.com>
Cc: arm-scmi@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-kernel@vger.kernel.org, James Buck <jbuck2005+linux@gmail.com>, 
 stable@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796824238; l=2327;
 i=jbuck2005@gmail.com; s=20261208; h=from:subject:message-id;
 bh=0HArSo2MJ4hcH5/9w/UqA8EEyCPfFvmKuO+dUVOBOM4=;
 b=17Lg82wNeiRI8JiV7Km7CHAtvwf1FDkgbLRyyEtTCH0mnoWMZOfjmWPf09SveBAG9E9Tz8+Vf
 xUGEvYEAhUyAeMeePzuoYR+TQjPKqYRz6fb6r7wEhO6ylSmDGDGH8Yc
X-Developer-Key: i=jbuck2005@gmail.com; a=ed25519;
 pk=LmNzr/W1tT/QVymgnQF1QVNS3MKhPSgg38UOQ0gYYGw=
X-Endpoint-Received: by B4 Relay for jbuck2005@gmail.com/20261208 with auth_id=1805
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: James Buck <jbuck2005+linux@gmail.com>

SENSOR_CONFIG_SET was introduced in version 2.0 of the SCMI sensor
protocol, but scmi_sensor_config_set() sends it whatever version the
platform reports. A platform that implements an older version fails
the request with whatever error its firmware picks, and callers cannot
tell that apart from a real failure to configure a sensor.

That matters since scmi-hwmon started to enable every sensor with
SENSOR_CONFIG_SET at probe and to drop the ones where that fails: on
such a platform it now drops all of them. The CIX Sky1 firmware
reports version 1.0 of the sensor protocol and is one of them.

Return -EOPNOTSUPP without sending anything when the platform reports
a sensor protocol version older than 2.0. From version 2.0 on the
command is mandatory, so a failure there is still reported as one.

Tested on an Orange Pi 6 (CIX Sky1, sensor protocol 1.0): all hwmon
channels and thermal zones of scmi-hwmon are kept again.

Fixes: 7b83c5f41088 ("firmware: arm_scmi: Add SCMI v3.0 sensor configuration support")
Cc: stable@vger.kernel.org
Signed-off-by: James Buck <jbuck2005+linux@gmail.com>
---
Changes in v2:
- Check the protocol version instead of asking the platform (Cristian).
- Fixes the sensor config commit instead of the hwmon one.
- Drop the scmi_protocol.h comment change.
- Patch 2/2 of v1 was applied by Guenter and is not resent.
- Link to v1: https://lore.kernel.org/r/20261208-scmi-cfg-v1-0-d5c3308f348d@gmail.com
---
 drivers/firmware/arm_scmi/sensors.c | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/drivers/firmware/arm_scmi/sensors.c b/drivers/firmware/arm_scmi/sensors.c
index 8cc78393c..91810ac5a 100644
--- a/drivers/firmware/arm_scmi/sensors.c
+++ b/drivers/firmware/arm_scmi/sensors.c
@@ -809,6 +809,10 @@ static int scmi_sensor_config_set(const struct scmi_protocol_handle *ph,
 	if (sensor_id >= si->num_sensors)
 		return -EINVAL;
 
+	/* SENSOR_CONFIG_SET was introduced in version 2.0 of the protocol */
+	if (PROTOCOL_REV_MAJOR(ph->version) < 0x2)
+		return -EOPNOTSUPP;
+
 	ret = ph->xops->xfer_get_init(ph, SENSOR_CONFIG_SET,
 				      sizeof(*msg), 0, &t);
 	if (ret)

---
base-commit: b83b037f934ea2bca81cc159e11e6814bb435ac7
change-id: 20261209-scmi-cfg-v2-91c50f566c8c

Best regards,
-- 
James Buck <jbuck2005@gmail.com>

