From: Daniel Nagy <andy1210@gmail.com>
Date: Sat, 02 Jan 2027 15:55:37 +0100
Subject: [PATCH] rtc: interface: Release the wakeup source when reading the
 time fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-rtc-wakeup-source-v1-1-5810fef407c1@gmail.com>
X-B4-Tracking: v=1; b=H4sIAOgPOWsC/yXMQQ6CMBBG4auQWTtJ2ygGr2JcQPuDgwmQGaomh
 Ltbdfkt3tvIoAKjS7WR4ikm81TgDxXFezsNYEnFFFw4O+8C6xr51T6QF7Y5awT72p361B3RhES
 lWxS9vH/P6+1vy92IuH5HtO8f97uvxXUAAAA=
X-Change-ID: 20270102-rtc-wakeup-source-1605fdb4e92d
To: Alexandre Belloni <alexandre.belloni@bootlin.com>
Cc: linux-rtc@vger.kernel.org, Daniel Nagy <info@danielnagy.dev>, 
 stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798901736; l=1628;
 i=andy1210@gmail.com; s=openduo20270102; h=from:subject:message-id;
 bh=0RFiu0KoxfoqRe0jRWE5mihIzQg7TAAmpLOjLyMMXVg=;
 b=7VC/8hONfrhUv8r7/FkFLyxXd1ijdA9AgRdng/fmNkL07M9S8nwNDhGOuKp1HzFgNp48aOSph
 fTwiAX4izuZDY5xV9VT9rsXbSIWeaFs2efkYhfH2WMGnxASrKIQnolg
X-Developer-Key: i=andy1210@gmail.com; a=ed25519;
 pk=/BLXJ/3rm31bumQicp0btL7AGbOzYt8CW9yJEr7e+J4=
X-Endpoint-Received: by B4 Relay for andy1210@gmail.com/openduo20270102 with auth_id=2098
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Daniel Nagy <info@danielnagy.dev>

rtc_set_time(), rtc_update_irq() and rtc_timer_enqueue() take the wakeup
source of the RTC with pm_stay_awake() and leave it to rtc_timer_do_work()
to release it at its end. When reading the time fails there, the function
returns early and the wakeup source stays active.

On a Microsoft Surface Duo 2 the firmware returns an error for the time of
the EFI RTC. The wakeup source of rtc-efi was then active from boot on,
which blocks every read of /sys/power/wakeup_count, so that a user space
suspend daemon could not use it.

Release the wakeup source on that path, too.

The bug was found and the fix was written with the help of Claude, an AI
coding assistant.

Fixes: e8ba8a2bc4f6 ("rtc: check if __rtc_read_time was successful in rtc_timer_do_work()")
Cc: stable@vger.kernel.org
Signed-off-by: Daniel Nagy <info@danielnagy.dev>
---
Tested on a Microsoft Surface Duo 2 with v7.3.4. On linux-next this is
build-tested only.
---
 drivers/rtc/interface.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/drivers/rtc/interface.c b/drivers/rtc/interface.c
index 96626f806..59fbbafb0 100644
--- a/drivers/rtc/interface.c
+++ b/drivers/rtc/interface.c
@@ -980,6 +980,8 @@ void rtc_timer_do_work(struct work_struct *work)
 again:
 	err = __rtc_read_time(rtc, &tm);
 	if (err) {
+		/* the callers' pm_stay_awake() must not be left active */
+		pm_relax(rtc->dev.parent);
 		mutex_unlock(&rtc->ops_lock);
 		return;
 	}

---
base-commit: 7fb701e686ca2395cb196a473617499557d0e56c
change-id: 20270102-rtc-wakeup-source-1605fdb4e92d

Best regards,
--  
Daniel Nagy <andy1210@gmail.com>

