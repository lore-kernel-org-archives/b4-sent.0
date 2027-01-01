From: Peter Favrholdt <linux@how.dk>
Date: Fri, 01 Jan 2027 22:58:23 +0100
Subject: [PATCH] ACPI: TAD: Clear expired timer wake status on resume and
 shutdown
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-acpi-tad-clear-wake-status-v1-1-af0d583f4f80@how.dk>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMwQqDMAwA0F+RnBdoA+Lcr8gOWc1ctqHS1CmI/
 76qx3d5K5hEFYNbsUKUn5oOfYa/FBBe3HeC2mYDOaqcdx45jIqJWwxf4YgzfwQtcZoMSyKqKyp
 rd2XIwRjlqcuRN/fTNj3eEtI+wrb9ATDdnf5+AAAA
X-Change-ID: 20270101-acpi-tad-clear-wake-status-52229725908a
To: "Rafael J. Wysocki" <rafael@kernel.org>, Len Brown <lenb@kernel.org>
Cc: linux-acpi@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Peter Favrholdt <linux@how.dk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798840703; l=4730;
 i=linux@how.dk; s=20261224; h=from:subject:message-id;
 bh=P62FcdzOrd0zM+F4w/jPV0aPg4Af5HCMpcW+eHkNWek=;
 b=YFwT7LPX31zlpPp+6YPEeHvRVSdnPydPJHDLl7XNZITVMKNS1M3tCFNut+ETMplKm3ZC8GNGB
 mmZFc9TiUW1AymMCphMIMKIt4gVZuGW/7vOl0ZgYGs8MEggm7HBwcJT
X-Developer-Key: i=linux@how.dk; a=ed25519;
 pk=cbkfs6tFdODedO7bUx/BY9J8nSjRKU9ajNzIcwblsC8=
X-Endpoint-Received: by B4 Relay for linux@how.dk/20261224 with auth_id=1987
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Per ACPI 6.6 Section 9.17.8-9.17.9, the platform sets wake status bits
in _GWS when an AC or DC TAD timer expires or wakes the system, and
OSPM is responsible for clearing them via _CWS.

Currently acpi-tad only calls _CWS during driver removal or explicit
sysfs writes. After an RTC wake from suspend-to-idle (where
DPM_FLAG_MAY_SKIP_RESUME may also skip .resume) or when an alarm
expires in S0, the uncleared _GWS wake latch can cause embedded
controllers (such as on the Lenovo Yoga Pro 9 15N1X11) to immediately
wake the system back up upon entering S5 for hibernation
(HIBERNATION_SHUTDOWN) or poweroff.

Clear non-zero _GWS status via _CWS in .complete and .shutdown
(leaving any unexpired future alarm with _GWS == 0 intact), and clear
stale _CWS status when programming or disabling alarms in
acpi_tad_rtc_set_alarm().

Signed-off-by: Peter Favrholdt <linux@how.dk>
---
 drivers/acpi/acpi_tad.c | 59 ++++++++++++++++++++++++++++++++++++++++++++-----
 1 file changed, 54 insertions(+), 5 deletions(-)

diff --git a/drivers/acpi/acpi_tad.c b/drivers/acpi/acpi_tad.c
index 72ede7f59..16cc5e38c 100644
--- a/drivers/acpi/acpi_tad.c
+++ b/drivers/acpi/acpi_tad.c
@@ -403,7 +403,7 @@ static ssize_t acpi_tad_policy_read(struct device *dev, char *buf, u32 timer_id)
 	return acpi_tad_wake_read(dev, buf, "_TIP", timer_id, policy_specval);
 }
 
-static int acpi_tad_clear_status(struct device *dev, u32 timer_id)
+static int __acpi_tad_clear_status(struct device *dev, u32 timer_id)
 {
 	acpi_handle handle = ACPI_HANDLE(dev);
 	union acpi_object args[] = {
@@ -418,10 +418,6 @@ static int acpi_tad_clear_status(struct device *dev, u32 timer_id)
 
 	args[0].integer.value = timer_id;
 
-	PM_RUNTIME_ACQUIRE(dev, pm);
-	if (PM_RUNTIME_ACQUIRE_ERR(&pm))
-		return -ENXIO;
-
 	guard(mutex)(&acpi_tad_aml_lock);
 
 	status = acpi_evaluate_integer(handle, "_CWS", &arg_list, &retval);
@@ -431,6 +427,15 @@ static int acpi_tad_clear_status(struct device *dev, u32 timer_id)
 	return 0;
 }
 
+static int acpi_tad_clear_status(struct device *dev, u32 timer_id)
+{
+	PM_RUNTIME_ACQUIRE(dev, pm);
+	if (PM_RUNTIME_ACQUIRE_ERR(&pm))
+		return -ENXIO;
+
+	return __acpi_tad_clear_status(dev, timer_id);
+}
+
 static int acpi_tad_status_write(struct device *dev, const char *buf, u32 timer_id)
 {
 	int ret, value;
@@ -738,6 +743,7 @@ static int acpi_tad_rtc_set_alarm(struct device *dev, struct rtc_wkalrm *t)
 			return -EINVAL;
 	}
 
+	__acpi_tad_clear_status(dev, ACPI_TAD_AC_TIMER);
 	ret = __acpi_tad_wake_set(dev, "_STV", ACPI_TAD_AC_TIMER, value);
 	if (ret && t->enabled)
 		return ret;
@@ -747,6 +753,7 @@ static int acpi_tad_rtc_set_alarm(struct device *dev, struct rtc_wkalrm *t)
 	 * as the AC alarm timer.
 	 */
 	if (dd->capabilities & ACPI_TAD_DC_WAKE) {
+		__acpi_tad_clear_status(dev, ACPI_TAD_DC_TIMER);
 		ret = __acpi_tad_wake_set(dev, "_STV", ACPI_TAD_DC_TIMER, value);
 		if (ret && t->enabled) {
 			__acpi_tad_wake_set(dev, "_STV", ACPI_TAD_AC_TIMER,
@@ -938,13 +945,55 @@ static int acpi_tad_probe(struct platform_device *pdev)
 	return 0;
 }
 
+static void acpi_tad_clear_timer_status(struct device *dev, u32 timer_id)
+{
+	unsigned long long retval;
+
+	if (!__acpi_tad_wake_read(dev, "_GWS", timer_id, &retval) && retval)
+		__acpi_tad_clear_status(dev, timer_id);
+}
+
+static void acpi_tad_clear_wakeup_status(struct device *dev)
+{
+	struct acpi_tad_driver_data *dd = dev_get_drvdata(dev);
+
+	if (!(dd->capabilities & (ACPI_TAD_AC_WAKE | ACPI_TAD_DC_WAKE)))
+		return;
+
+	PM_RUNTIME_ACQUIRE(dev, pm);
+	if (PM_RUNTIME_ACQUIRE_ERR(&pm))
+		return;
+
+	if (dd->capabilities & ACPI_TAD_AC_WAKE)
+		acpi_tad_clear_timer_status(dev, ACPI_TAD_AC_TIMER);
+
+	if (dd->capabilities & ACPI_TAD_DC_WAKE)
+		acpi_tad_clear_timer_status(dev, ACPI_TAD_DC_TIMER);
+}
+
+static void acpi_tad_shutdown(struct platform_device *pdev)
+{
+	acpi_tad_clear_wakeup_status(&pdev->dev);
+}
+
+static void __maybe_unused acpi_tad_complete(struct device *dev)
+{
+	acpi_tad_clear_wakeup_status(dev);
+}
+
+static const struct dev_pm_ops __maybe_unused acpi_tad_pm_ops = {
+	.complete = acpi_tad_complete,
+};
+
 static struct platform_driver acpi_tad_driver = {
 	.driver = {
 		.name = "acpi-tad",
 		.acpi_match_table = acpi_tad_ids,
 		.dev_groups = acpi_tad_groups,
+		.pm = pm_sleep_ptr(&acpi_tad_pm_ops),
 	},
 	.probe = acpi_tad_probe,
+	.shutdown = acpi_tad_shutdown,
 };
 MODULE_DEVICE_TABLE(acpi, acpi_tad_ids);
 

---
base-commit: 7161004595a766697526af856704f9cebad77ff6
change-id: 20270101-acpi-tad-clear-wake-status-52229725908a

Best regards,
--  
Peter Favrholdt <linux@how.dk>

