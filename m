From: James Buck <jbuck2005@gmail.com>
Date: Tue, 08 Dec 2026 15:26:52 -0500
Subject: [PATCH RESEND 1/2] firmware: arm_scmi: sensors: Report a missing
 SENSOR_CONFIG_SET
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-scmi-cfg-v1-1-d5c3308f348d@gmail.com>
References: <20261208-scmi-cfg-v1-0-d5c3308f348d@gmail.com>
In-Reply-To: <20261208-scmi-cfg-v1-0-d5c3308f348d@gmail.com>
To: Sudeep Holla <sudeep.holla@kernel.org>, 
 Cristian Marussi <cristian.marussi@arm.com>, 
 Guenter Roeck <linux@roeck-us.net>
Cc: arm-scmi@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-hwmon@vger.kernel.org, linux-kernel@vger.kernel.org, 
 James Buck <jbuck2005+linux@gmail.com>, stable@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796761611; l=3023;
 i=jbuck2005@gmail.com; s=20261208; h=from:subject:message-id;
 bh=KIXRPVgcJovmS0Qnhl9cgwA3AyGVJYZDoqJ7Y8BHZJQ=;
 b=N8LMC1aqi1gZLXHA981JerFUxx5XjFdDmhl0TYfbZMHYtRt7MZ6bztjV8R3hmEyeOoiwMRC/R
 B/84O1A2sioCkF5OX1biDbomm4ybOePyTLyeDGZk9ht7aL4NnbP9rLk
X-Developer-Key: i=jbuck2005@gmail.com; a=ed25519;
 pk=LmNzr/W1tT/QVymgnQF1QVNS3MKhPSgg38UOQ0gYYGw=
X-Endpoint-Received: by B4 Relay for jbuck2005@gmail.com/20261208 with auth_id=1805
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: James Buck <jbuck2005+linux@gmail.com>

SENSOR_CONFIG_SET was added in version 2.0 of the SCMI sensor
protocol. Platforms that implement an older version of the protocol,
or leave the command out, still get the request from
scmi_sensor_config_set() and fail it with whatever error their
firmware picks. Callers cannot tell that apart from a real failure to
configure a sensor.

That matters since scmi-hwmon started to enable every sensor with
SENSOR_CONFIG_SET at probe and to drop the ones where that fails: on
such a platform it now drops all of them.

Ask the platform once, with PROTOCOL_MESSAGE_ATTRIBUTES, whether it
implements SENSOR_CONFIG_SET, and return -EOPNOTSUPP from
scmi_sensor_config_set() without sending anything when it does not.

Fixes: 72804d1631b3 ("hwmon: (scmi) Enable sensors to assure they can be read")
Cc: stable@vger.kernel.org
Signed-off-by: James Buck <jbuck2005+linux@gmail.com>
---
 drivers/firmware/arm_scmi/sensors.c | 12 ++++++++++++
 include/linux/scmi_protocol.h       |  3 ++-
 2 files changed, 14 insertions(+), 1 deletion(-)

diff --git a/drivers/firmware/arm_scmi/sensors.c b/drivers/firmware/arm_scmi/sensors.c
index 8cc78393c..6ff377e35 100644
--- a/drivers/firmware/arm_scmi/sensors.c
+++ b/drivers/firmware/arm_scmi/sensors.c
@@ -216,6 +216,7 @@ struct scmi_sensor_update_notify_payld {
 struct sensors_info {
 	bool notify_trip_point_cmd;
 	bool notify_continuos_update_cmd;
+	bool config_set_cmd;
 	int num_sensors;
 	int max_requests;
 	u64 reg_addr;
@@ -809,6 +810,9 @@ static int scmi_sensor_config_set(const struct scmi_protocol_handle *ph,
 	if (sensor_id >= si->num_sensors)
 		return -EINVAL;
 
+	if (!si->config_set_cmd)
+		return -EOPNOTSUPP;
+
 	ret = ph->xops->xfer_get_init(ph, SENSOR_CONFIG_SET,
 				      sizeof(*msg), 0, &t);
 	if (ret)
@@ -1164,6 +1168,14 @@ static int scmi_sensors_protocol_init(const struct scmi_protocol_handle *ph)
 	ret = scmi_sensor_attributes_get(ph, sinfo);
 	if (ret)
 		return ret;
+
+	/*
+	 * SENSOR_CONFIG_SET only exists from version 2.0 of the protocol,
+	 * so ask the platform whether it implements it.
+	 */
+	sinfo->config_set_cmd =
+		!ph->hops->protocol_msg_check(ph, SENSOR_CONFIG_SET, NULL);
+
 	sinfo->sensors = devm_kzalloc_objs(ph->dev, *sinfo->sensors,
 					   sinfo->num_sensors);
 	if (!sinfo->sensors)
diff --git a/include/linux/scmi_protocol.h b/include/linux/scmi_protocol.h
index 3f7cc35eb..c64803863 100644
--- a/include/linux/scmi_protocol.h
+++ b/include/linux/scmi_protocol.h
@@ -510,7 +510,8 @@ enum scmi_sensor_class {
  *			     supports it and if the @reading array size of
  *			     @count entry equals the sensor num_axis
  * @config_get: Get sensor current configuration
- * @config_set: Set sensor current configuration
+ * @config_set: Set sensor current configuration; returns -EOPNOTSUPP if the
+ *		platform does not implement SENSOR_CONFIG_SET
  */
 struct scmi_sensor_proto_ops {
 	int (*count_get)(const struct scmi_protocol_handle *ph);

-- 
2.53.0

