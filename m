From: Daniel Nagy <andy1210@gmail.com>
Date: Sat, 02 Jan 2027 16:35:12 +0100
Subject: [PATCH v2] rtc: interface: Release the wakeup source when reading
 the time fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-rtc-wakeup-source-v2-1-48d79ad8f9c0@gmail.com>
X-B4-Tracking: v=1; b=H4sIAC8ZOWsC/yXMQQ6CQAxG4auQrm0yNKLRqxgXMPOj1QRIy6gJ4
 e6MuvwW7y3kMIXTuVrI8FLXcSiQXUXx3g43sKZikiDHUAdhmyO/2yfyxD5mi+D6EJo+dXucJFH
 pJkOvn9/zcv3bc/dAnL8jWtcN3JX9N3UAAAA=
X-Change-ID: 20270102-rtc-wakeup-source-1605fdb4e92d
To: Alexandre Belloni <alexandre.belloni@bootlin.com>
Cc: linux-rtc@vger.kernel.org, Daniel Nagy <info@danielnagy.dev>, 
 stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798904111; l=2498;
 i=andy1210@gmail.com; s=openduo20270102; h=from:subject:message-id;
 bh=mfo+znbIHMprBPPW/KrGVLFIub2J6FGDXn03zyo9Q5Q=;
 b=mwThRdz+MVEcIvfI5tOGoGTcf5jzRR8hKzwEvEdMUG2d6rf3pcNOGkDKiAjBkck30s0BQiedX
 ZGRhcKIhB6FBOqhTrn0x7nQ1/412x0c4DFVCcwNLkJ2SAr1jWj3IpeZ
X-Developer-Key: i=andy1210@gmail.com; a=ed25519;
 pk=/BLXJ/3rm31bumQicp0btL7AGbOzYt8CW9yJEr7e+J4=
X-Endpoint-Received: by B4 Relay for andy1210@gmail.com/openduo20270102 with auth_id=2098
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Daniel Nagy <info@danielnagy.dev>

rtc_set_time(), rtc_update_irq() and rtc_timer_enqueue() take the wakeup
source of the RTC with pm_stay_awake() and leave it to rtc_timer_do_work()
to release it at its end. When reading the time fails there, the function
returns early and the wakeup source stays active.

On a Microsoft Surface Duo 2 the EFI RTC holds no valid date after boot, so
reading it fails. With CONFIG_RTC_SYSTOHC the kernel tries to set it once
the system time is synchronized. From then on the wakeup source of rtc-efi
stayed active, which blocks every read of /sys/power/wakeup_count, so that
a user space suspend daemon could not use it.

Release the wakeup source on that path, too, but only while the RTC is
registered: afterwards its parent may be freed. rtc->ops is cleared under
ops_lock when the RTC is unregistered, and the lock is held here.

The bug was found and the fix was written with the help of Claude, an AI
coding assistant.

Fixes: e8ba8a2bc4f6 ("rtc: check if __rtc_read_time was successful in rtc_timer_do_work()")
Cc: stable@vger.kernel.org
Signed-off-by: Daniel Nagy <info@danielnagy.dev>
---
Changes in v2:
- Only call pm_relax() while the RTC is registered: its parent may be freed
  afterwards (found by the Sashiko AI review).
- Describe more exactly when the read fails on the Surface Duo 2.
- Link to v1: https://lore.kernel.org/r/20270102-rtc-wakeup-source-v1-1-5810fef407c1@gmail.com

Tested on a Microsoft Surface Duo 2 with v7.3.4: 50 RTC_SET_TIME calls on
the EFI RTC, whose time cannot be read, and the wakeup source was released
each time. The case of an unregistered RTC is from reading the code, it was
not reproduced. On linux-next this is build-tested only.
---
 drivers/rtc/interface.c | 6 ++++++
 1 file changed, 6 insertions(+)

diff --git a/drivers/rtc/interface.c b/drivers/rtc/interface.c
index 96626f806..79987efa8 100644
--- a/drivers/rtc/interface.c
+++ b/drivers/rtc/interface.c
@@ -980,6 +980,12 @@ void rtc_timer_do_work(struct work_struct *work)
 again:
 	err = __rtc_read_time(rtc, &tm);
 	if (err) {
+		/*
+		 * The callers' pm_stay_awake() must not be left active. Without
+		 * ops the RTC is unregistered and its parent may be gone.
+		 */
+		if (rtc->ops)
+			pm_relax(rtc->dev.parent);
 		mutex_unlock(&rtc->ops_lock);
 		return;
 	}

---
base-commit: 7fb701e686ca2395cb196a473617499557d0e56c
change-id: 20270102-rtc-wakeup-source-1605fdb4e92d

Best regards,
--  
Daniel Nagy <andy1210@gmail.com>

