From: Peter Favrholdt <linux@how.dk>
Date: Sat, 02 Jan 2027 18:50:38 +0100
Subject: [PATCH v3 2/2] ACPI: TAD: Fall back to _STV(0) when disabling wake
 timers
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-acpi-tad-clear-wake-status-v3-2-db1b928d709f@how.dk>
References: <20270102-acpi-tad-clear-wake-status-v3-0-db1b928d709f@how.dk>
In-Reply-To: <20270102-acpi-tad-clear-wake-status-v3-0-db1b928d709f@how.dk>
To: "Rafael J. Wysocki" <rafael@kernel.org>, Len Brown <lenb@kernel.org>
Cc: linux-acpi@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Peter Favrholdt <linux@how.dk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798912236; l=3420;
 i=linux@how.dk; s=20261224; h=from:subject:message-id;
 bh=F7udGYxI/fkktcUreH6AhFkfbcQtFm3ji9CSnmNhTdE=;
 b=u2DKUfCkowMW3sHHCNrmnbO2NOVMQ5NFlpC0MaeZR10F8o6j7LgUs4R+Li1BmzzJqWE+c7w65
 /ifTAn5BYh2APZByoBM+m7ZPWzZIJh02Sd4ZTW6JC/FoRfcEUkiv636
X-Developer-Key: i=linux@how.dk; a=ed25519;
 pk=cbkfs6tFdODedO7bUx/BY9J8nSjRKU9ajNzIcwblsC8=
X-Endpoint-Received: by B4 Relay for linux@how.dk/20261224 with auth_id=1987
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Per ACPI 6.6 Section 9.17.10, passing ACPI_TAD_WAKE_DISABLED (0xffffffff)
to _STV disables a TAD wake timer. However, on some platforms (such as the
Lenovo Yoga Pro 9 15N1X11, 83SR), the embedded controller firmware rejects
_STV(0xffffffff) with a non-zero failure status (mapped to -EIO by
__acpi_tad_wake_set()), leaving the timer armed in the EC and causing an
unwanted wake from S4/S5 if an alarm was previously programmed and then
disabled. On this firmware, passing 0 to _STV succeeds and disarms the
timer.

Update __acpi_tad_disable_timer() to fall back to _STV(0) when
_STV(ACPI_TAD_WAKE_DISABLED) fails, and route writing "disabled" to the
sysfs {ac,dc}_alarm attributes through acpi_tad_disable_timer() so all
timer-disable paths (RTC, sysfs, and driver removal) use the fallback
consistently.

Also treat a _TIV return value of 0 (no seconds remaining, or disabled via
_STV(0)) as disabled in acpi_tad_rtc_read_alarm() rather than reporting an
active alarm expiring at the current timestamp.

Signed-off-by: Peter Favrholdt <linux@how.dk>
---
 drivers/acpi/acpi_tad.c | 24 ++++++++++++++++++++----
 1 file changed, 20 insertions(+), 4 deletions(-)

diff --git a/drivers/acpi/acpi_tad.c b/drivers/acpi/acpi_tad.c
index 7c61805d1..64fe4bc75 100644
--- a/drivers/acpi/acpi_tad.c
+++ b/drivers/acpi/acpi_tad.c
@@ -206,8 +206,20 @@ static int __acpi_tad_wake_set(struct device *dev, char *method, u32 timer_id,
 
 static int __acpi_tad_disable_timer(struct device *dev, u32 timer_id)
 {
-	return __acpi_tad_wake_set(dev, "_STV", timer_id,
-				   ACPI_TAD_WAKE_DISABLED);
+	int ret;
+
+	/*
+	 * Per ACPI 6.6 Section 9.17.10, passing ACPI_TAD_WAKE_DISABLED
+	 * (0xffffffff) to _STV disables the timer.  However, some embedded
+	 * controller firmwares (e.g. Lenovo Yoga Pro 9 15N1X11) reject
+	 * 0xffffffff and expect a timer value of 0 to disable the countdown.
+	 */
+	ret = __acpi_tad_wake_set(dev, "_STV", timer_id,
+				  ACPI_TAD_WAKE_DISABLED);
+	if (ret)
+		ret = __acpi_tad_wake_set(dev, "_STV", timer_id, 0);
+
+	return ret;
 }
 
 static int __acpi_tad_wake_read(struct device *dev, char *method, u32 timer_id,
@@ -397,6 +409,9 @@ static const char *alarm_specval = "disabled";
 static int acpi_tad_alarm_write(struct device *dev, const char *buf,
 				u32 timer_id)
 {
+	if (sysfs_streq(buf, alarm_specval))
+		return acpi_tad_disable_timer(dev, timer_id);
+
 	return acpi_tad_wake_write(dev, buf, "_STV", timer_id, alarm_specval);
 }
 
@@ -823,7 +838,8 @@ static int acpi_tad_rtc_read_alarm(struct device *dev, struct rtc_wkalrm *t)
 	 * The value returned by _TIV should be the number of seconds till the
 	 * expiration of the timer, represented as a 32-bit integer, or the
 	 * special ACPI_TAD_WAKE_DISABLED value meaning that the timer has
-	 * been disabled.
+	 * been disabled.  Some firmwares return 0 when the timer is expired
+	 * or disabled via the _STV(0) fallback, so treat 0 as disabled too.
 	 */
 	ret = __acpi_tad_wake_read(dev, "_TIV", ACPI_TAD_AC_TIMER, &retval);
 	if (ret)
@@ -834,7 +850,7 @@ static int acpi_tad_rtc_read_alarm(struct device *dev, struct rtc_wkalrm *t)
 
 	t->pending = 0;
 
-	if (retval != ACPI_TAD_WAKE_DISABLED) {
+	if (retval && retval != ACPI_TAD_WAKE_DISABLED) {
 		t->enabled = 1;
 		rtc_time64_to_tm(rtc_tm_to_time64(&tm_now) + retval, &t->time);
 	} else {

-- 
2.98.0

