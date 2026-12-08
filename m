From: James Buck <jbuck2005@gmail.com>
Subject: [PATCH 0/2] hwmon: (scmi) Keep sensors on platforms without
 SENSOR_CONFIG_SET
Date: Tue, 08 Dec 2026 15:22:39 -0500
Message-Id: <20261208-scmi-cfg-v1-0-05705bc92b5b@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIwML3eLk3Ezd5LR03bTEpBSLJKNEw9RESyWg8oKi1LTMCrBR0bG1tQB
 3SIZ0WgAAAA==
X-Change-ID: 20261208-scmi-cfg-fabd8b2a1ea9
To: Sudeep Holla <sudeep.holla@kernel.org>, 
 Cristian Marussi <cristian.marussi@arm.com>, 
 Guenter Roeck <linux@roeck-us.net>
Cc: arm-scmi@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-hwmon@vger.kernel.or, linux-kernel@vger.kernel.orgg, 
 James Buck <jbuck2005+linux@gmail.com>, stable@vger.kernel.org, 
 Marek Vasut <marek.vasut@mailbox.org>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796761360; l=1939;
 i=jbuck2005@gmail.com; s=20261208; h=from:subject:message-id;
 bh=wibCjZKFlSy67kQYJXa/JtbhzsXx+2C6dDfZBWXm+bg=;
 b=jBQhqJcQqe1nybww8Pwp1FfZv1I/XNOqGRGkKa9D4BqGHWqlHCk53FNECkBp5280Rs1dWXqoT
 apsGIpyKGPQA8vNSRx8IMuK2ctOEux9WvmGOKzaz6CES4V/GLIMo3oj
X-Developer-Key: i=jbuck2005@gmail.com; a=ed25519;
 pk=LmNzr/W1tT/QVymgnQF1QVNS3MKhPSgg38UOQ0gYYGw=
X-Endpoint-Received: by B4 Relay for jbuck2005@gmail.com/20261208 with auth_id=1805
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since v7.4-rc3 (and 7.3.7 in stable), scmi-hwmon enables every sensor
with SENSOR_CONFIG_SET before it exposes the channel, and leaves the
sensor out when that fails. Platforms whose firmware does not
implement SENSOR_CONFIG_SET (it only exists from version 2.0 of the
sensor protocol) fail it for every sensor, so they lose all of their
SCMI hwmon channels and thermal zones. The thermal zones have been
lost since 72804d1631b3 ("hwmon: (scmi) Enable sensors to assure they
can be read"); 68af85b730f9 extended that to the hwmon channels.

The CIX Sky1 firmware on my Orange Pi 6 is such a platform.

Patch 1 makes the sensor protocol ask the platform once, with
PROTOCOL_MESSAGE_ATTRIBUTES, whether SENSOR_CONFIG_SET is there, and
return -EOPNOTSUPP instead of sending it when it is not. Patch 2 keeps
the sensor in scmi-hwmon in that case.

Patch 2 needs patch 1, so it may be simplest to take both through one
tree.

Tested on an Orange Pi 6 (CIX Sky1, sensor protocol 1.0) with 7.3.8:
all 20 SCMI sensors and 13 thermal zones are registered and follow the
load.

Based on v7.4-rc6, as fixes for the current cycle; both patches also
apply to hwmon-next. On Sudeep's for-next/arm_fw/updates, where SCMI
moves to drivers/firmware/arm/scmi/, patch 1 conflicts in one context
line only (devm_kcalloc() vs devm_kzalloc_objs()). I can send a version
on that branch if that is preferred.

---
James Buck (2):
      firmware: arm_scmi: sensors: Report a missing SENSOR_CONFIG_SET
      hwmon: (scmi) Keep sensors the platform cannot configure

 drivers/firmware/arm_scmi/sensors.c | 12 ++++++++++++
 drivers/hwmon/scmi-hwmon.c          |  7 ++++++-
 include/linux/scmi_protocol.h       |  3 ++-
 3 files changed, 20 insertions(+), 2 deletions(-)
---
base-commit: a881f0a88e12fc971c84ea699875540ecc3681e0
change-id: 20261208-scmi-cfg-fabd8b2a1ea9

Best regards,
-- 
James Buck <jbuck2005@gmail.com>

