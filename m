From: =?utf-8?q?Eren_=C3=96zen?= <erenozen@protonmail.com>
Date: Thu, 17 Dec 2026 07:30:47 +0300
Subject: [PATCH] platform/x86: huawei-wmi: Fix charge thresholds on the
 MateBook 16s
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261217-charge-mode-fix-cref-v1-1-a9f322259551@protonmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/x3MQQqDQAwF0KuErA2YoSrMVUoXOvmjWVRLBoog3
 r3Qd4B3cUM4Gme6OPD15sfOmbQjLtu8rxA3zsSpT6MmnaRsc6yQ92GQ6qeUQJXe1AzLpEN9cEf
 8CVQ//+3zdd8/ov35E2YAAAA=
X-Change-ID: 20261217-charge-mode-fix-cref-0d1ddeb715f4
To: Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>, 
 =?utf-8?q?Eren_=C3=96zen?= <erenozen@protonmail.com>
Cc: platform-driver-x86@vger.kernel.org, linux-kernel@vger.kernel.org, 
 =?utf-8?q?Christoph_M=C3=BCllner?= <christophm30@gmail.com>, 
 Fuwei Xie <12313607@mail.sustech.edu.cn>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797481851; l=4833;
 i=erenozen@protonmail.com; s=20261110; h=from:subject:message-id;
 bh=Z3a5sAbrmNf5rjQu7rs1TBkFEEacqk6RMg2dYq2zHp8=;
 b=kNHpp2Y+A2jsDgFecSThCv3OGkfZEjH44xJSGKzWAj4O0SiE1kYQwF543UKJAIm8sNsXrLb4N
 UVObwOC9Ap1Bmc7cguG1O6LcGxMGvDvhbsE777vaLRQij65I1nhbUa2
X-Developer-Key: i=erenozen@protonmail.com; a=ed25519;
 pk=tPAwfVmIbYF3QziJ3LcoTIZDU12BsjVK+EkAB9nN1gA=
X-Endpoint-Received: by B4 Relay for erenozen@protonmail.com/20261110 with auth_id=1479
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Christoph tested commit bc1e05a16227 ("platform/x86: huawei-wmi: Set
battery charge thresholds through \SBCM") on a MateBook 16s (CREF-XX),
which also has \GBCM and \SBCM, and found two problems.

The driver writes 0/100 as 0/0 through \SBCM. That turns the limit off
on the MateBook 16 (CREM-WXX9), but not on the CREF-XX, where the
battery kept discharging on AC after 60/80. With 0/100 in charge mode 1,
both machines charge again, so write it as is and turn an end of 0 into
100.

On the CREF-XX, \GBCM reports mode 4 while the EC enforces the
thresholds set through \SBTT, so after the in-tree driver had set 60/80,
the driver reported 0/100. Read the thresholds only from \GBTT again.
This brings back stale values in one case: after an older kernel has
turned the limit off through \SBTT, both machines report the old
thresholds until the next write. The CREM-WXX9 is then in mode 4, which
ignores them.

Fixes: bc1e05a16227 ("platform/x86: huawei-wmi: Set battery charge thresholds through \SBCM")
Reported-by: Christoph Müllner <christophm30@gmail.com>
Closes: https://lore.kernel.org/all/CAHB2gtQC9WCuFS621_8c4HW=KqFS9xP827kmDz0O-FGFVhnk-A@mail.gmail.com/
Assisted-by: Claude:claude-opus-5-5
Signed-off-by: Eren Özen <erenozen@protonmail.com>
---
Ilpo, this fixes bc1e05a16227 in review-ilpo-next. Folding it into that
commit is fine with me.

Tested on the MateBook 16 (CREM-WXX9, BIOS 2.32) with the module built
for Fedora's 7.3.8, charger connected: 0/40 stopped charging at 61%,
and 0/100 made it charge again, also after \SBTT 0/0 had put the EC in
mode 4. "0 0" and "40 0" are written with an end of 100. After a reload
in mode 4, writes still go through \SBCM.

Christoph, could you test it on the CREF-XX?
---
 drivers/platform/x86/huawei-wmi.c | 38 ++++++++++----------------------------
 1 file changed, 10 insertions(+), 28 deletions(-)

diff --git a/drivers/platform/x86/huawei-wmi.c b/drivers/platform/x86/huawei-wmi.c
index b1be08c94604..3bb2ccc62c91 100644
--- a/drivers/platform/x86/huawei-wmi.c
+++ b/drivers/platform/x86/huawei-wmi.c
@@ -400,15 +400,14 @@ static void huawei_wmi_kbd_backlight_setup(struct device *dev)
  * returns the charge mode, a parameter of unknown meaning and the two
  * thresholds in bytes 1 to 4, and \SBCM takes them in bytes 2 to 5.
  *
- * On the MateBook 16 (CREM-WXX9), the EC only enforces the end threshold
- * from \GBTT in charge modes 1 to 3, and 0/0 means no limit. \GBTT also
- * returns thresholds set through \SBCM, but not the other way round.
- * \SBTT 0/0 switches the EC to mode 4 ("smart charge"), which ignores the
- * thresholds, and a later \SBTT write does not always switch it back, so
- * write through \SBCM in mode 1 instead.
+ * On the MateBook 16 (CREM-WXX9), \SBTT 0/0 switches the EC to charge mode
+ * 4 ("smart charge"), which ignores the thresholds, and a later \SBTT write
+ * does not always switch it back, so write through \SBCM in mode 1 instead.
+ * \GBTT also returns thresholds set through \SBCM, so keep reading them from
+ * there. Don't use the mode for reading: the MateBook 16s (CREF-XX) reports
+ * mode 4 while the EC enforces the thresholds set through \SBTT.
  */
 #define HWMI_CHARGE_MODE_THRESHOLDS	1
-#define HWMI_CHARGE_MODE_PRESET_LAST	3
 
 struct hwmi_charge_mode {
 	u8 mode;
@@ -450,8 +449,9 @@ static int huawei_wmi_charge_mode_set(int start, int end)
 	if (err)
 		return err;
 
-	if (start == 0 && end == 100)
-		end = 0;
+	/* 0/0 keeps the old limit on the MateBook 16s, so write an end of 100. */
+	if (!end)
+		end = 100;
 
 	arg.values.mode = HWMI_CHARGE_MODE_THRESHOLDS;
 	arg.values.start = start;
@@ -465,24 +465,6 @@ static int huawei_wmi_battery_get(int *start, int *end)
 	u8 ret[HWMI_BUF_SIZE];
 	int err, i, s, e;
 
-	if (huawei_wmi->charge_mode_available) {
-		struct hwmi_charge_mode values;
-
-		err = huawei_wmi_charge_mode_get(&values);
-		if (err)
-			return err;
-
-		/* The thresholds are not used in the other charge modes. */
-		if (values.mode < HWMI_CHARGE_MODE_THRESHOLDS ||
-		    values.mode > HWMI_CHARGE_MODE_PRESET_LAST) {
-			if (start)
-				*start = 0;
-			if (end)
-				*end = 100;
-			return 0;
-		}
-	}
-
 	err = huawei_wmi_cmd(BATTERY_THRESH_GET, ret, sizeof(ret));
 	if (err)
 		return err;
@@ -494,7 +476,7 @@ static int huawei_wmi_battery_get(int *start, int *end)
 		e = ret[i];
 	} while (i > 2 && !ret[i--]);
 
-	/* A 0/0 pair means that charging is not limited. */
+	/* 0/0 is returned when no limit has been set. */
 	if (huawei_wmi->charge_mode_available && !s && !e)
 		e = 100;
 

---
base-commit: 14d4d49ed486d30fc4f54c22d04ec50f249d58e8
change-id: 20261217-charge-mode-fix-cref-0d1ddeb715f4

Best regards,
-- 
Eren Özen <erenozen@protonmail.com>

