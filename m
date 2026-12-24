From: Peter Favrholdt <linux@how.dk>
Date: Thu, 24 Dec 2026 11:22:21 +0100
Subject: [PATCH] ACPI: thermal: Skip NVIDIA N1x power telemetry zones
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-acpi-thermal-skip-n1x-power-zones-v1-1-429fdfd2159b@how.dk>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXNyw7CIBBG4VdpZu0kgE1jfBXjgtJfO16AMFUbm
 767qMtvc85CiiJQ2jcLFTxFJcUKu2kojD6ewTJUkzOus8617EMWnkaUu7+xXiVztDPn9ELhd4p
 Qxs4a323bIRhDtZMLTjL/Hofj3/roLwjTN0zr+gHYNLrfhQAAAA==
X-Change-ID: 20261224-acpi-thermal-skip-n1x-power-zones-e810a634dc00
To: "Rafael J. Wysocki" <rafael@kernel.org>, 
 Zhang Rui <rui.zhang@intel.com>, Len Brown <lenb@kernel.org>
Cc: linux-acpi@vger.kernel.org, Peter Favrholdt <linux@how.dk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798107741; l=2415;
 i=linux@how.dk; s=20261224; h=from:subject:message-id;
 bh=IuI2IkIBhhw1zXpk1E9xZJDLFv81wiHDw5ZiJYCDy6Q=;
 b=6+B4nEdZF6I0dLKxMUxXdPvzzvIJ2/ZbU5onZAFj8wphzXp/4qurPO0ZUEsRiqicaqE+o0f8N
 VTVEbLkQ4xLDcl5tr/C+CAE3RPf0gCa81+QzlDPQsFQevF6inaG9Y1F
X-Developer-Key: i=linux@how.dk; a=ed25519;
 pk=cbkfs6tFdODedO7bUx/BY9J8nSjRKU9ajNzIcwblsC8=
X-Endpoint-Received: by B4 Relay for linux@how.dk/20261224 with auth_id=1987
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

NVIDIA N1x laptop firmware exposes system and SoC average power in
milliwatts through ACPI thermal zones \_TZ.PSYS and \_TZ.PSOC, with _CRT
set to 0x7fffffff.  Because acpi-thermal treats _TMP as decidegrees
Kelvin, these zones report bogus temperatures of hundreds of degrees
Celsius to user space (e.g. 13618 mW -> 1088 C on a Lenovo Yoga Pro 9
15N1X11 at idle), while the eight real thermal zones report normal SoC
temperatures.

Skip PSYS and PSOC in acpi_thermal_probe() when the NVIDIA N1x power
telemetry device (ACPI HID NVDA8810 with PLID == 2) is present and _CRT
returns 0x7fffffff.

Signed-off-by: Peter Favrholdt <linux@how.dk>
---
 drivers/acpi/thermal.c | 30 ++++++++++++++++++++++++++++++
 1 file changed, 30 insertions(+)

diff --git a/drivers/acpi/thermal.c b/drivers/acpi/thermal.c
index 3d0674492..493ad16bc 100644
--- a/drivers/acpi/thermal.c
+++ b/drivers/acpi/thermal.c
@@ -786,6 +786,33 @@ static void acpi_thermal_zone_free(void *data)
 	kfree(tz);
 }
 
+/*
+ * NVIDIA N1x (NVDA8810, PLID == 2) firmware reports system and SoC power
+ * in milliwatts via \_TZ.PSYS and \_TZ.PSOC with _CRT == 0x7fffffff.
+ */
+static bool acpi_thermal_is_n1x_power_zone(struct acpi_device *device)
+{
+	const char *bid = acpi_device_bid(device);
+	unsigned long long plid, crt;
+	struct acpi_device *mtel;
+	acpi_status status;
+
+	if (strcmp(bid, "PSYS") && strcmp(bid, "PSOC"))
+		return false;
+
+	mtel = acpi_dev_get_first_match_dev("NVDA8810", NULL, -1);
+	if (!mtel)
+		return false;
+
+	status = acpi_evaluate_integer(mtel->handle, "PLID", NULL, &plid);
+	acpi_dev_put(mtel);
+	if (ACPI_FAILURE(status) || plid != 2)
+		return false;
+
+	status = acpi_evaluate_integer(device->handle, "_CRT", NULL, &crt);
+	return ACPI_SUCCESS(status) && crt == 0x7fffffff;
+}
+
 static int acpi_thermal_probe(struct platform_device *pdev)
 {
 	struct thermal_trip trip_table[ACPI_THERMAL_MAX_NR_TRIPS] = { 0 };
@@ -802,6 +829,9 @@ static int acpi_thermal_probe(struct platform_device *pdev)
 	if (!device)
 		return -ENODEV;
 
+	if (acpi_thermal_is_n1x_power_zone(device))
+		return -ENODEV;
+
 	tz = kzalloc_obj(struct acpi_thermal);
 	if (!tz)
 		return -ENOMEM;

---
base-commit: 7161004595a766697526af856704f9cebad77ff6
change-id: 20261224-acpi-thermal-skip-n1x-power-zones-e810a634dc00

Best regards,
--  
Peter Favrholdt <linux@how.dk>

