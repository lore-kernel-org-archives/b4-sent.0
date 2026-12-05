From: Farhan <khan.10.0412@gmail.com>
Date: Sat, 05 Dec 2026 13:10:51 +0500
Subject: [PATCH 3/3] platform/x86: uniwill-laptop: Notify userspace about
 Fn and super key lock changes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261205-rp15-v1-3-ae8475100ed4@gmail.com>
References: <20261205-rp15-v1-0-ae8475100ed4@gmail.com>
In-Reply-To: <20261205-rp15-v1-0-ae8475100ed4@gmail.com>
To: Armin Wolf <W_Armin@gmx.de>, Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>
Cc: platform-driver-x86@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Farhan <khan.10.0412@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796458248; l=2862;
 i=khan.10.0412@gmail.com; s=20261015; h=from:subject:message-id;
 bh=JxE2JexpMMI4eNBE4izpj3LT9efFceHeLvkZ0lnDFzk=;
 b=xwU2mzRuwAMipuYhHMMZojJDPgbBuBU3zcv8U47WrHPji8TFM2uFthaB99sUdwKwsbrRDVJl1
 uzHcINC0MvICBVmqYNxlq+wI6bE86fuP9QwNNUncs3Gj5LeM3ecJiKc
X-Developer-Key: i=khan.10.0412@gmail.com; a=ed25519;
 pk=RYXGxEnc8JS0U9o2+L5ep74H0QzCy/meWJdVhjgwcQE=
X-Endpoint-Received: by B4 Relay for khan.10.0412@gmail.com/20261015 with auth_id=1749
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Userspace (for example an on-screen display) can poll fn_lock and
super_key_enable to follow the lock states, but only Fn lock changes made
with the Fn lock key are currently signalled.

Writing fn_lock does not cause the EC to send an event, so notify from
the store function as well. The EC does send events when the super key
lock changes, both from the keyboard and through super_key_enable, so
notify super_key_enable when one of them arrives instead of passing it to
the (ignoring) keymap.

Document that both files can be polled.

Assisted-by: LLM
Signed-off-by: Farhan <khan.10.0412@gmail.com>
---
 Documentation/ABI/testing/sysfs-driver-uniwill-laptop |  6 ++++++
 drivers/platform/x86/uniwill/uniwill-acpi.c           | 12 ++++++++++++
 2 files changed, 18 insertions(+)

diff --git a/Documentation/ABI/testing/sysfs-driver-uniwill-laptop b/Documentation/ABI/testing/sysfs-driver-uniwill-laptop
index 5f7eccb2d..e9bc275ea 100644
--- a/Documentation/ABI/testing/sysfs-driver-uniwill-laptop
+++ b/Documentation/ABI/testing/sysfs-driver-uniwill-laptop
@@ -8,6 +8,9 @@ Description:
 
 		Reading this file returns the current enable status of the FN lock functionality.
 
+		The file can be polled for changes, including those made with the
+		Fn lock key.
+
 What:		/sys/bus/platform/devices/INOU0000:XX/super_key_enable
 Date:		November 2025
 KernelVersion:	6.19
@@ -18,6 +21,9 @@ Description:
 
 		Reading this file returns the current enable status of the super key.
 
+		The file can be polled for changes, including those made with the
+		super key lock key.
+
 What:		/sys/bus/platform/devices/INOU0000:XX/touchpad_toggle_enable
 Date:		November 2025
 KernelVersion:	6.19
diff --git a/drivers/platform/x86/uniwill/uniwill-acpi.c b/drivers/platform/x86/uniwill/uniwill-acpi.c
index 18190a8a8..a0f4f5b5a 100644
--- a/drivers/platform/x86/uniwill/uniwill-acpi.c
+++ b/drivers/platform/x86/uniwill/uniwill-acpi.c
@@ -762,6 +762,9 @@ static ssize_t fn_lock_store(struct device *dev, const struct device_attribute *
 	if (ret < 0)
 		return ret;
 
+	/* Unlike Fn+Esc, this does not cause the EC to send an event */
+	sysfs_notify(&dev->kobj, NULL, "fn_lock");
+
 	return count;
 }
 
@@ -2330,6 +2333,15 @@ static int uniwill_notifier_call(struct notifier_block *nb, unsigned long action
 
 		sysfs_notify(&data->dev->kobj, NULL, "fn_lock");
 
+		return NOTIFY_OK;
+	case UNIWILL_OSD_SUPER_KEY_DISABLE:
+	case UNIWILL_OSD_SUPER_KEY_ENABLE:
+	case UNIWILL_OSD_SUPER_KEY_STATE_CHANGED:
+		if (!uniwill_device_supports(data, UNIWILL_FEATURE_SUPER_KEY))
+			return NOTIFY_DONE;
+
+		sysfs_notify(&data->dev->kobj, NULL, "super_key_enable");
+
 		return NOTIFY_OK;
 	case UNIWILL_OSD_KB_LED_LEVEL0:
 		if (!uniwill_device_supports(data, UNIWILL_FEATURE_KEYBOARD_BACKLIGHT))

-- 
2.53.0

