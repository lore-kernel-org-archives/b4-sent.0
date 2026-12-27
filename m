From: Peter Favrholdt <linux@how.dk>
Date: Sun, 27 Dec 2026 19:43:58 +0100
Subject: [PATCH v2] platform/x86: ideapad-laptop: Drop unused SERIO_I8042
 dependency
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-ideapad-drop-serio-i8042-v2-1-9cd5ff1b7ad9@how.dk>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42NQQ6CMBBFr0Jm7Rg6VousvIdhQdtBqgklLaKGc
 HdbvIDLl/z33wKRg+MIdbFA4NlF54cEtCvA9O1wY3Q2MVBJJ0GkEnI7thZt8CNm2aOrSkmo7IG
 k7pQ5awNJHwN37r1dX5sfx6e+s5nyX170Lk4+fLb2LPLuj8wsUKCuJEkqFR/JXHr/2tsHNOu6f
 gFJ+ho9zwAAAA==
X-Change-ID: 20261227-ideapad-drop-serio-i8042-7d324bf7c9bc
To: Mark Pearson <mpearson-lenovo@squebb.ca>, 
 "Derek J. Clark" <derekjohn.clark@gmail.com>, Rong Zhang <i@rong.moe>, 
 Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>, 
 Ike Panhc <ikepanhc@gmail.com>
Cc: platform-driver-x86@vger.kernel.org, Peter Favrholdt <linux@how.dk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798397038; l=1952;
 i=linux@how.dk; s=20261224; h=from:subject:message-id;
 bh=R6HLONPaykHcV0KpgrqpZx3GFCWhhLPKDb7jFbt9yIY=;
 b=SazLrOfqpueeQWZFOOdi1E11SnFw6xj+vhi+qEy7xfw4AbBS1dIDheNdi1gwCUI908+4uvl2a
 UVxzcVkuBnAD0CyvJ5K+X7N2LU3TGWRxqrl0+T6Cc+wFphxYJaSvD5r
X-Developer-Key: i=linux@how.dk; a=ed25519;
 pk=cbkfs6tFdODedO7bUx/BY9J8nSjRKU9ajNzIcwblsC8=
X-Endpoint-Received: by B4 Relay for linux@how.dk/20261224 with auth_id=1987
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since ideapad-laptop switched PS/2 touchpad toggling from i8042_command()
to an input handler (ideapad_tpswitch), it no longer calls any i8042 APIs.

Remove the unused <linux/i8042.h> include and SERIO_I8042 Kconfig
dependency so the driver can be built without CONFIG_SERIO_I8042.

Fixes: 9b53eafc32de ("platform/x86: ideapad-laptop: do not poke keyboard controller")
Reviewed-by: Rong Zhang <i@rong.moe>
Signed-off-by: Peter Favrholdt <linux@how.dk>
---
Changes in v2:
- Add Fixes and Rong's Reviewed-by tags (omitting Cc: stable since
  9b53eafc32de landed in v7.5-rc1).
- Link to v1: https://patch.msgid.link/20261227-ideapad-drop-serio-i8042-v1-1-b8424207e52c@how.dk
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

