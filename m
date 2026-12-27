From: Peter Favrholdt <linux@how.dk>
Date: Sun, 27 Dec 2026 15:56:06 +0100
Subject: [PATCH] platform/x86: ideapad-laptop: Drop unused SERIO_I8042
 dependency
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-ideapad-drop-serio-i8042-v1-1-b8424207e52c@how.dk>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMPQ6DMAxA4asgz7UEBpHCVaoO+TGtO5AogQop4
 u4EGL/hvQyJo3CCscoQ+S9J/FzQPCqwXz1/GMUVA9XUN0SqkHXQDl30Ac/YozzrjlC5ljozKTs
 YCyUPkSfZrvXrfTut5sd2OX+w7wdakfCUfAAAAA==
X-Change-ID: 20261227-ideapad-drop-serio-i8042-7d324bf7c9bc
To: Mark Pearson <mpearson-lenovo@squebb.ca>, 
 "Derek J. Clark" <derekjohn.clark@gmail.com>, Rong Zhang <i@rong.moe>, 
 Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>, 
 Ike Panhc <ikepanhc@gmail.com>
Cc: platform-driver-x86@vger.kernel.org, Peter Favrholdt <linux@how.dk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798383394; l=1602;
 i=linux@how.dk; s=20261224; h=from:subject:message-id;
 bh=eXzJlWmT/gPdjxdLt2IGdV+12NqImkLTxLiy0cNcnPo=;
 b=SYZbbEMrJ+ovrfqjbk+OKEsZSZgOPtyuPcuOk+yJ6OtvEgArTUweHVLFWzeTCVxeJoZdEGTse
 oKaxkec1TevBBnuJ8VgpBcWgynqddqvoUBeSvioIqYGphCkuMd50VVy
X-Developer-Key: i=linux@how.dk; a=ed25519;
 pk=cbkfs6tFdODedO7bUx/BY9J8nSjRKU9ajNzIcwblsC8=
X-Endpoint-Received: by B4 Relay for linux@how.dk/20261224 with auth_id=1987
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since ideapad-laptop switched PS/2 touchpad toggling from i8042_command()
to an input handler (ideapad_tpswitch), it no longer calls any i8042 APIs.

Remove the unused <linux/i8042.h> include and SERIO_I8042 Kconfig
dependency so the driver can be built without CONFIG_SERIO_I8042.

Signed-off-by: Peter Favrholdt <linux@how.dk>
---
 drivers/platform/x86/lenovo/Kconfig          | 1 -
 drivers/platform/x86/lenovo/ideapad-laptop.c | 1 -
 2 files changed, 2 deletions(-)

diff --git a/drivers/platform/x86/lenovo/Kconfig b/drivers/platform/x86/lenovo/Kconfig
index d0bfa6673b..fd0daef830 100644
--- a/drivers/platform/x86/lenovo/Kconfig
+++ b/drivers/platform/x86/lenovo/Kconfig
@@ -8,7 +8,6 @@ config IDEAPAD_LAPTOP
 	depends on ACPI
 	depends on ACPI_BATTERY
 	depends on RFKILL && INPUT
-	depends on SERIO_I8042
 	depends on BACKLIGHT_CLASS_DEVICE
 	depends on ACPI_VIDEO || ACPI_VIDEO = n
 	depends on ACPI_WMI || ACPI_WMI = n
diff --git a/drivers/platform/x86/lenovo/ideapad-laptop.c b/drivers/platform/x86/lenovo/ideapad-laptop.c
index 882d0e83dd..bc41e7a328 100644
--- a/drivers/platform/x86/lenovo/ideapad-laptop.c
+++ b/drivers/platform/x86/lenovo/ideapad-laptop.c
@@ -21,7 +21,6 @@
 #include <linux/device.h>
 #include <linux/dev_printk.h>
 #include <linux/dmi.h>
-#include <linux/i8042.h>
 #include <linux/init.h>
 #include <linux/input.h>
 #include <linux/input/sparse-keymap.h>

---
base-commit: 47c288728a64eb14e1a8f739bcb6309dcb0173e7
change-id: 20261227-ideapad-drop-serio-i8042-7d324bf7c9bc

Best regards,
--  
Peter Favrholdt <linux@how.dk>

