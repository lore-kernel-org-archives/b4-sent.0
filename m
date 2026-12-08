From: James Buck <jbuck2005@gmail.com>
Date: Tue, 08 Dec 2026 12:59:19 -0500
Subject: [PATCH] watchdog: sbsa_gwdt: restore WOR on resume
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-sbsa-wor2-v1-1-d286d54fadd6@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIwML3eKk4kTd8vwiI91kC0sjQ0sjE2OjNEMloPqCotS0zAqwWdGxtbU
 AxmNeOFsAAAA=
X-Change-ID: 20261208-sbsa-wor2-c892192432f1
To: Wim Van Sebroeck <wim@linux-watchdog.org>, 
 Guenter Roeck <linux@roeck-us.net>
Cc: linux-watchdog@vger.kernel.org, James Buck <jbuck2005+linux@gmail.com>, 
 stable@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796752759; l=2725;
 i=jbuck2005@gmail.com; s=20261208; h=from:subject:message-id;
 bh=fPdylOCYy3Ro6DM2/oVeW87AESDZydjNMi4sLrwuvMk=;
 b=orVQzZ5DrRfo6UJMCXGDengyfuC1BAC4QeldqlG2b6Ag/7R1o6sbeve1sg1UIphmBiRuBaB4n
 DEjQDW9f2ijCHapz6tmqDmN2YCwMOkfqeIoA6RI9r5jmmYeoHofBOeh
X-Developer-Key: i=jbuck2005@gmail.com; a=ed25519;
 pk=LmNzr/W1tT/QVymgnQF1QVNS3MKhPSgg38UOQ0gYYGw=
X-Endpoint-Received: by B4 Relay for jbuck2005@gmail.com/20261208 with auth_id=1805
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: James Buck <jbuck2005+linux@gmail.com>

The driver programs the watchdog offset register (WOR) at probe and
when the timeout changes, and only toggles WCS.EN across system sleep.
It assumes that WOR keeps its value while the system is suspended.

The SBSA does not require firmware to preserve WOR across a system
suspend, and the firmware on the Orange Pi 6 (CIX Sky1, ACPI) does not:
after resuming from deep suspend (S3), both WCS and WOR read back as 0.
The watchdog is disabled at that point, so nothing happens until it is
next enabled. When systemd then opens /dev/watchdog to arm it for the
reboot, sbsa_gwdt_start() sets WCS.EN with WOR = 0, the watchdog
expires immediately and resets the system before the kernel has shut
down its devices. On this board that happens about 0.2 s after
reboot.target is reached, and the NVMe drive records an unsafe
shutdown for every reboot that follows a suspend.

Program WOR from the current timeout at resume, before the watchdog
can be enabled again. Writing WOR also refreshes the watchdog, so this
is safe whether or not it is running.

Tested on an Orange Pi 6 with firmware dated 2026-11-18: three cycles
of two deep suspends followed by a warm reboot. Before this change the
board was reset 0.2 s after reboot.target; with it, every reboot shuts
the NVMe drive down and restarts normally, and the drive's unsafe
shutdown count stays the same.

Fixes: 57d2caaabfc7 ("Watchdog: introduce ARM SBSA watchdog driver")
Cc: stable@vger.kernel.org
Signed-off-by: James Buck <jbuck2005+linux@gmail.com>
---
Applies to watchdog-next; board-tested on a 7.3.8 kernel.
---
 drivers/watchdog/sbsa_gwdt.c | 9 ++++++++-
 1 file changed, 8 insertions(+), 1 deletion(-)

diff --git a/drivers/watchdog/sbsa_gwdt.c b/drivers/watchdog/sbsa_gwdt.c
index 537c48b88..34c9aaad2 100644
--- a/drivers/watchdog/sbsa_gwdt.c
+++ b/drivers/watchdog/sbsa_gwdt.c
@@ -431,11 +431,18 @@ static int __maybe_unused sbsa_gwdt_suspend(struct device *dev)
 	return 0;
 }
 
-/* Enable watchdog if necessary */
+/* Restore the timeout and enable watchdog if necessary */
 static int __maybe_unused sbsa_gwdt_resume(struct device *dev)
 {
 	struct sbsa_gwdt *gwdt = dev_get_drvdata(dev);
 
+	/*
+	 * Firmware is not required to preserve WOR across system sleep, and
+	 * some clear it. Enabling the watchdog with WOR = 0 makes it expire
+	 * at once, so program it again before it can be enabled.
+	 */
+	sbsa_gwdt_set_timeout(&gwdt->wdd, gwdt->wdd.timeout);
+
 	if (watchdog_hw_running(&gwdt->wdd))
 		sbsa_gwdt_start(&gwdt->wdd);
 

---
base-commit: 132681e73aefe274eb369854f6d142f125be5a32
change-id: 20261208-sbsa-wor2-c892192432f1

Best regards,
-- 
James Buck <jbuck2005@gmail.com>

