From: Chanwoo Park <pcw1658@gmail.com>
Date: Fri, 01 Jan 2027 20:06:48 +0900
Subject: [PATCH v2] ACPI: battery: fix signed 16-bit mA*mV power rate
 overflow
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-acpi-battery-s16-mw-v2-1-82858d88cc8b@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32Nyw6CMBBFf8XM2jGdQhVd+R+GRRkLjJFH2ooSw
 r8LuHd5knPPnSA4Ly7AZTeBd4ME6doF9H4HXNu2cij3hUErfVKkCC33goWN0fkRAx2xeaM5K0p
 1mRlVaFiWvXelfLbqLf9xeBUPx3FNrUYtIXZ+3G4HWr3/DwMhoWY2Ji2zhJPkWjVWngfuGsjne
 f4CvPCyR8gAAAA=
X-Change-ID: 20270101-acpi-battery-s16-mw-590142f850b2
To: "Rafael J. Wysocki" <rafael@kernel.org>, Len Brown <lenb@kernel.org>
Cc: linux-acpi@vger.kernel.org, Chanwoo Park <pcw1658@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798801609; l=2982;
 i=pcw1658@gmail.com; s=20261231; h=from:subject:message-id;
 bh=xLDXXWbs+VXSHzT7uHxaMYSrLyaMyCV2uM+l+fb7KW0=;
 b=FuzXWr9Bisvk1oQiC3Yav17toXFDR5ljlxKrez5Uxo+Eip17tM4+siqh+imCpF5UzNNE51LA3
 bRtU3ATx2oFCg7+cXb5Qy7ScuB20V/+ug3DUKLQZSpJkAJN6tb5vHec
X-Developer-Key: i=pcw1658@gmail.com; a=ed25519;
 pk=nhPk1g8Olo1Anc9sKGQp99ThZKX06Z4+sUzzZslmvmU=
X-Endpoint-Received: by B4 Relay for pcw1658@gmail.com/20261231 with auth_id=2066
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ACPI battery already corrects buggy DSDTs that expose a negative signed
16-bit current as a large positive value when reporting in mA
(ACPI_BATTERY_POWER_UNIT_MA).

However, some firmware (observed on HP OmniBook 5 Laptop 14-mh0xxx/9022,
BIOS F.03) reports power in mW (power_unit == 0) after multiplying a raw
16-bit two's-complement current by voltage, resulting in transient ~765 W
readings whenever the underlying s16 current is negative.

When reporting in mW with an implausibly large rate (> 500 W), recover the
implied raw mA value; if it is negative as s16, recompute the rate using
abs((s16)raw_ma) and log a one-time FW_BUG warning.

Tested on HP OmniBook 5 14-mh0xxx: reliably catches and corrects the
transient ~765 W spikes in daily use.

Signed-off-by: Chanwoo Park <pcw1658@gmail.com>
---
Changes in v2:
- Use !battery->power_unit instead of undeclared ACPI_BATTERY_POWER_UNIT_MW
  (reported by kernel test robot <lkp@intel.com>).
- Explicitly include <linux/math64.h> for div_u64().
- Link to v1: https://patch.msgid.link/20270101-acpi-battery-s16-mw-v1-1-2cc554f83c33@gmail.com

To: "Rafael J. Wysocki" <rafael@kernel.org>
To: Len Brown <lenb@kernel.org>
Cc: linux-acpi@vger.kernel.org
---
 drivers/acpi/battery.c | 20 ++++++++++++++++++++
 1 file changed, 20 insertions(+)

diff --git a/drivers/acpi/battery.c b/drivers/acpi/battery.c
index ab1a7a0db..e37ddbb44 100644
--- a/drivers/acpi/battery.c
+++ b/drivers/acpi/battery.c
@@ -18,6 +18,7 @@
 #include <linux/kfifo.h>
 #include <linux/list.h>
 #include <linux/lockdep.h>
+#include <linux/math64.h>
 #include <linux/module.h>
 #include <linux/mutex.h>
 #include <linux/platform_device.h>
@@ -735,6 +736,25 @@ static int acpi_battery_get_state(struct acpi_battery *battery)
 		pr_warn_once(FW_BUG "(dis)charge rate invalid.\n");
 	}
 
+	/* Some ECs (e.g. HP OmniBook 5 14-mh0xxx) report power in mW but
+	 * compute mA * mV from an unsigned 16-bit two's-complement mA reading,
+	 * producing bogus ~765 W spikes when the underlying signed 16-bit
+	 * current is negative.
+	 */
+	if (!battery->power_unit &&
+	    battery->rate_now != ACPI_BATTERY_VALUE_UNKNOWN &&
+	    battery->voltage_now > 0 && battery->rate_now > 500000) {
+		u32 raw_ma = div_u64((u64)battery->rate_now * 1000 +
+				     battery->voltage_now / 2,
+				     battery->voltage_now);
+		if ((s16)raw_ma < 0) {
+			battery->rate_now = div_u64((u64)abs((s16)raw_ma) *
+						    battery->voltage_now,
+						    1000);
+			pr_warn_once(FW_BUG "(dis)charge power rate invalid (signed16 mA*mV).\n");
+		}
+	}
+
 	if (test_bit(ACPI_BATTERY_QUIRK_PERCENTAGE_CAPACITY, &battery->flags)
 	    && battery->capacity_now >= 0 && battery->capacity_now <= 100)
 		battery->capacity_now = (battery->capacity_now *

---
base-commit: f69035c81d74357401522b7e4275fa6d7f482a85
change-id: 20270101-acpi-battery-s16-mw-590142f850b2

Best regards,
--  
Chanwoo Park <pcw1658@gmail.com>

