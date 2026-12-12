From: Slava Birin <slavabirin1@yandex.ru>
Date: Sun, 13 Dec 2026 00:13:29 +0100
Subject: [PATCH] platform/asus: asus-wmi: Downgrade fan curve default
 warning to debug
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-asus-wmi-fan-curve-debug-v1-1-d41adb5db4e0@yandex.ru>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQrCMBBG4auUWTvgxFLQq4iLNPnbjmCUjGmF0
 rsb7fJbvLeSISuMLs1KGbOaPlOFHBoKk08jWGM1uaPrxMmJvRXj5aE8+MSh5Bkc0ZeRW+AcYxB
 pY0c1f2UM+vmvr7fdVvo7wvv3o237AiLmJ358AAAA
X-Change-ID: 20261213-asus-wmi-fan-curve-debug-4ee9ddc114d6
To: Corentin Chary <corentin.chary@gmail.com>, 
 "Luke D. Jones" <luke@ljones.dev>, Denis Benato <denis.benato@linux.dev>
Cc: platform-driver-x86@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Armandas Kvietkus <armandas.kvietkus@proton.me>, fxzxaxon@outlook.com, 
 Slava Birin <slavabirin1@yandex.ru>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797117212; l=1682;
 i=slavabirin1@yandex.ru; s=20261208; h=from:subject:message-id;
 bh=lT5pfMsq9bfaYFjET/LzlyPkPQzHYDMe3T86LB+GCaY=;
 b=8YnzzYCqgXc/TkBmGJDs0QKQYTaz0YG5XnAiK9y4pqHlHh4ekTh+1WRu5G61QnhSHE8iXXuDI
 X1jEV086qKUDkn2F+3eo3aF5Q0zRfNwRQgfJMYkdvq1U2jVqNpwrTnc
X-Developer-Key: i=slavabirin1@yandex.ru; a=ed25519;
 pk=lCMJTKIqpFN0JekBqI0LyzjdOZEYZxVJ4VIx403ESMA=
X-Endpoint-Received: by B4 Relay for slavabirin1@yandex.ru/20261208 with auth_id=1794
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the firmware does not support custom fan curves,
fan_curve_check_present() probes ASUS_WMI_DEVID_CPU_FAN_CURVE,
ASUS_WMI_DEVID_GPU_FAN_CURVE, and ASUS_WMI_DEVID_MID_FAN_CURVE via
fan_curve_get_factory_default(). On unsupported laptops (such as the
ASUS Vivobook 15 M1502YA), asus_wmi_evaluate_method_buf() returns
-ENODEV, which fan_curve_check_present() treats as non-fatal, yet
fan_curve_get_factory_default() logs three pr_warn() messages on every
boot.

Downgrade the log message in fan_curve_get_factory_default() from
pr_warn() to pr_debug().

Tested on an ASUS Vivobook 15 M1502YA: the three
fan_curve_get_factory_default() warnings no longer appear in dmesg.

Reported-by: fxzxaxon@outlook.com
Closes: https://bugzilla.kernel.org/show_bug.cgi?id=221441
Signed-off-by: Slava Birin <slavabirin1@yandex.ru>
---
 drivers/platform/asus/asus-wmi.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/platform/asus/asus-wmi.c b/drivers/platform/asus/asus-wmi.c
index 552080ff5..100274697 100644
--- a/drivers/platform/asus/asus-wmi.c
+++ b/drivers/platform/asus/asus-wmi.c
@@ -3672,7 +3672,7 @@ static int fan_curve_get_factory_default(struct asus_wmi *asus, u32 fan_dev)
 	err = asus_wmi_evaluate_method_buf(asus->dsts_id, fan_dev, mode, buf,
 					   FAN_CURVE_BUF_LEN);
 	if (err) {
-		pr_warn("%s (0x%08x) failed: %d\n", __func__, fan_dev, err);
+		pr_debug("%s (0x%08x) failed: %d\n", __func__, fan_dev, err);
 		return err;
 	}
 

---
base-commit: 651456dcd86b1c066076ab895490e8557e2dcf9e
change-id: 20261213-asus-wmi-fan-curve-debug-4ee9ddc114d6

Best regards,
--  
Slava Birin <slavabirin1@yandex.ru>

