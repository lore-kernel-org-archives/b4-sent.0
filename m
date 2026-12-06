From: Igor Velkov <iav@iav.lv>
Date: Sun, 06 Dec 2026 21:32:41 +0000
Subject: [PATCH] alarmtimer: Define wakeup_ctl only with CONFIG_RTC_CLASS
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-alarmtimer-unused-wakeup-ctl-v1-1-046e3a811a93@iav.lv>
X-B4-Tracking: v=1; b=H4sIAHjUFWsC/x3MQQ6CMBAF0KuQWTsJbZCAVzEuSvuFiVDJlKIJ4
 e42Lt/mHZSggkS36iDFLknescBcKvKTiyNYQjHZ2rbG1i272emyyQLlHHNC4I97Ia/st5mbrvM
 Ivbn2dqBSrIqnfP/9/XGeP7XS0ShuAAAA
To: John Stultz <jstultz@google.com>, Thomas Gleixner <tglx@kernel.org>, 
 Stephen Boyd <sboyd@kernel.org>, Miroslav Lichvar <mlichvar@redhat.com>
Cc: linux-kernel@vger.kernel.org, kernel test robot <lkp@intel.com>, 
 Igor Velkov <iav@iav.lv>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1609; i=iav@iav.lv;
 h=from:subject:message-id; bh=Z92Zn1/Br2Ysf7hQaT1nK3Pp4BVv8m3FrGtRfQJP9YA=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNmiVyob9MRDrhzsbs92PWg9SevlrCcszSyfL/YVp38zf
 hjSqX+no5SFQYyLQVZMkWXCIY1bGUuu/vX3MH8AM4eVCWQIAxenAEykagkjw3+2nO9F96Yl7Xn6
 hvfO/s3Kitue5sxJYtzm79X+mGVPqg4jw1bGb6zHFT6Hru7KnMG8Wrp/bs6J3bwv/+TLOW7wCFl
 4gQkA
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since commit c82831781ec2 ("alarmtimer: Replace the freezer delta with
per type expiry times") all users of wakeup_ctl are under
CONFIG_RTC_CLASS. A build with CONFIG_POSIX_TIMERS=y and
CONFIG_RTC_CLASS=n warns:

  kernel/time/alarmtimer.c:66:26: warning: 'wakeup_ctl' defined but not used [-Wunused-variable]

Define it only with CONFIG_RTC_CLASS.

Fixes: c82831781ec2 ("alarmtimer: Replace the freezer delta with per type expiry times")
Reported-by: kernel test robot <lkp@intel.com>
Closes: https://lore.kernel.org/oe-kbuild-all/20261206215200.6PPpY1Jg-lkp@intel.com/
Signed-off-by: Igor Velkov <iav@iav.lv>
---
 kernel/time/alarmtimer.c | 5 +----
 1 file changed, 1 insertion(+), 4 deletions(-)

diff --git a/kernel/time/alarmtimer.c b/kernel/time/alarmtimer.c
index 02cba70b36ec..281b24bc71e8 100644
--- a/kernel/time/alarmtimer.c
+++ b/kernel/time/alarmtimer.c
@@ -53,7 +53,7 @@ static struct alarm_base {
 	ktime_t			freezer_expires;
 } alarm_bases[ALARM_NUMTYPE];
 
-#if defined(CONFIG_POSIX_TIMERS) || defined(CONFIG_RTC_CLASS)
+#ifdef CONFIG_RTC_CLASS
 /**
  * struct rtc_wakeup - State for waking the system from suspend on alarms
  * @rtc:	RTC programmed on suspend, NULL if none
@@ -67,9 +67,6 @@ struct rtc_wakeup {
 };
 
 static struct rtc_wakeup wakeup_ctl;
-#endif
-
-#ifdef CONFIG_RTC_CLASS
 
 /**
  * alarmtimer_has_rtcdev - Check whether an RTC can wake the system for alarms

---
base-commit: cf991ba56293172546a929eac2ce2a40d80975b4
change-id: 20261206-alarmtimer-unused-wakeup-ctl-488ced91592b

Best regards,
-- 
Igor Velkov <iav@iav.lv>

