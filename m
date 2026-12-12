From: Dickson Wu <dickson.wu@certik.com>
Date: Sat, 12 Dec 2026 11:55:27 +0000
Subject: [PATCH 6.1.y] firmware: arm_scmi: Roll back partial protocol table
 registration
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-scmi-61-v1-1-554a2aa1fa3f@certik.com>
X-B4-Tracking: v=1; b=H4sIAC42HWsC/y2MSQ7CMAwAv1L5jAsOEAFfQRyyGGoEaRUXBKr6d
 xLgOKPRTKCchRUOzQSZn6LSpwK0aCB0Ll0YJRYGszKWDBnUcBe0hG7neBv3ZONmDaUeMp/l9T0
 dwbbUvuH00/rwVw5jvdTQO2X02aXQVaWc4tj3N6x++b/DPH8A/y4geJoAAAA=
X-Change-ID: 20261212-scmi-61-a8ae5d916d43
To: stable@vger.kernel.org
Cc: Sudeep Holla <sudeep.holla@kernel.org>, 
 linux-arm-kernel@lists.infradead.org, 
 Cristian Marussi <cristian.marussi@arm.com>, arm-scmi@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797076527; l=2899;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=fSu0BTj5AbuhvdKJCOoEjis5QCd9P7ks23f0e0VRrpM=;
 b=ru2SwA4OqMealPMUj0ZIcK3sVU9SHn9dkt55NOkHsGb3cEbhRNsRaz/NhfJFueVawlQ+TOLhP
 l4UJyNsAn0lCRZqaxl7b7mXaPSxkm8Azk+US3LEbXFj5olr9QtJFAlI
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Sudeep Holla <sudeep.holla@kernel.org>

commit 2224b622260ba590ab56ea1585d6bf7610be25b2 upstream.

scmi_protocol_table_register() can leave earlier requests registered when
a later entry in the same ID table fails. Each request retains a pointer
to the driver's ID table, so a failed module load can leave a dangling
pointer after the module storage is released.

Unrequest only the successfully registered prefix, in reverse order,
before returning the failure. Leave the failed entry and the remaining
entries untouched because matching requests can be owned by another
driver.

Fixes: 2858f6e5f064 ("firmware: arm_scmi: Add multiple protocols registration support")
Reported-by: Sashiko <sashiko-bot@kernel.org>
Link: https://patch.msgid.link/20260722173521.2184378-1-sudeep.holla@kernel.org
Signed-off-by: Sudeep Holla <sudeep.holla@kernel.org>
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
Tested on v6.1.194: allmodconfig W=1 build of
drivers/firmware/arm_scmi/scmi-module.o, base vs patched, with the
same two existing genksyms warnings and nothing new. Boots under
QEMU/KVM; the guest has no SCMI firmware, so the rollback path itself
is build-only.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.
---
 drivers/firmware/arm_scmi/bus.c | 31 ++++++++++++++++++++-----------
 1 file changed, 20 insertions(+), 11 deletions(-)

diff --git a/drivers/firmware/arm_scmi/bus.c b/drivers/firmware/arm_scmi/bus.c
index ef70232511873..4c716ef1bd50f 100644
--- a/drivers/firmware/arm_scmi/bus.c
+++ b/drivers/firmware/arm_scmi/bus.c
@@ -134,17 +134,6 @@ static int scmi_protocol_device_request(const struct scmi_device_id *id_table)
 	return ret;
 }
 
-static int scmi_protocol_table_register(const struct scmi_device_id *id_table)
-{
-	int ret = 0;
-	const struct scmi_device_id *entry;
-
-	for (entry = id_table; entry->name && ret == 0; entry++)
-		ret = scmi_protocol_device_request(entry);
-
-	return ret;
-}
-
 /**
  * scmi_protocol_device_unrequest  - Helper to unrequest a device
  *
@@ -190,6 +179,26 @@ static void scmi_protocol_device_unrequest(const struct scmi_device_id *id_table
 	}
 }
 
+static int scmi_protocol_table_register(const struct scmi_device_id *id_table)
+{
+	const struct scmi_device_id *entry;
+	int ret;
+
+	for (entry = id_table; entry->name; entry++) {
+		ret = scmi_protocol_device_request(entry);
+		if (ret)
+			goto err_unrequest;
+	}
+
+	return 0;
+
+err_unrequest:
+	while (entry != id_table)
+		scmi_protocol_device_unrequest(--entry);
+
+	return ret;
+}
+
 static void
 scmi_protocol_table_unregister(const struct scmi_device_id *id_table)
 {

---
base-commit: 4560fa720c48d7341a248bbd0d722db71ba6b421
change-id: 20261212-scmi-61-a8ae5d916d43

Best regards,
--  
Dickson Wu <dickson.wu@certik.com>

