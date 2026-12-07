From: Bin Luo <luob87709@gmail.com>
To: bleung@chromium.org, tzungbi@kernel.org, abhishekpandit@chromium.org
Cc: jthies@google.com, akuchynski@chromium.org, groeck@chromium.org, 
 chrome-platform@lists.linux.dev, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org
Subject: [PATCH 2/3] platform/chrome: cros_typec_altmode: disable work on
 altmode release
Date: Mon, 07 Dec 2026 18:54:41 +0800
Message-ID: <20261207105439.380-3-luob87709@gmail.com>
In-Reply-To: <20261207105439.380-1-luob87709@gmail.com>
References: <20261207105439.380-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796640879; l=4058;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=ksnyFMYIZrRs7h2SUdevt4dgYQUNBqjfjL08IqW7Ttw=;
 b=C1RifRpJARRCylwpA2gAOIKB1AeQwi6YDGX9OsOrNboznkLblk6pAmaOTYn87pnZ5XLEPy8na
 b5UiElmb/yfAW48Ha0wwnvw7juhRciFYPaw95nqq4fEb61oeXOxbU0j
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

cros_typec_register_displayport() and cros_typec_register_thunderbolt()
allocate driver data with devm_kzalloc_obj() on &alt->dev and initialize
adata->work with cros_typec_altmode_work(). That work item is scheduled
from five functions (six schedule_work() call sites):
cros_typec_altmode_enter(), cros_typec_altmode_exit(),
cros_typec_displayport_vdm(), cros_typec_thunderbolt_vdm(), and
cros_typec_displayport_status_update().

However, adata->work is never cancelled or disabled before altmode
teardown. When typec_unregister_altmode() unregisters the device,
devres_release_all() (during device_del()/device_release()) frees the
devm-managed adata and device_release() then frees alt while
cros_typec_altmode_work() may still be queued or running, causing a
use-after-free of both adata and alt.

Reproduced on unpatched v7.4-rc4 in QEMU KVM via a KUnit lifecycle test
that schedules adata->work via VDM/status update and immediately calls
typec_unregister_altmode():

  ODEBUG: free active (active state 0) object: 000000009f944d51
          object type: work_struct hint: cros_typec_altmode_work+0x0/0x270
  Call Trace:
   debug_check_no_obj_freed+0x4b7/0x600
   kfree+0x2e0/0x530
   release_nodes+0xbe/0x120
   devres_release_all+0x105/0x170
   device_del+0x574/0xcf0
   device_unregister+0x12/0x30

And with no_debug_objects:

  BUG: KASAN: slab-use-after-free in dev_vprintk_emit+0x336/0x350
  Read of size 8 at addr ffff888008498008 by task kworker/0:1/12
  Workqueue: events cros_typec_altmode_work
  Call Trace:
   dev_vprintk_emit+0x336/0x350
   _dev_err+0xda/0x110
   cros_typec_altmode_work+0x1b3/0x270
  Allocated by task 62:
   typec_register_altmode+0x124/0xbf0
   cros_typec_register_displayport+0x43/0x360
  Freed by task 62:
   kfree+0x308/0x530
   device_release+0xcd/0x240

Register a devm action right after INIT_WORK() to call
disable_work_sync(&adata->work). Because devres actions execute in LIFO
order during device_del()/device_release() in process context, the work
item is synchronized and permanently disabled while both adata and alt
are still valid. If devm_add_action_or_reset() fails before
mutex_init(), disable_work_sync() is safe because adata->work has not
been scheduled and disable_work_sync() does not touch adata->lock.

Fixes: dbb3fc0ffa95 ("platform/chrome: cros_ec_typec: Displayport support")
Fixes: 3b00be26b16a ("platform/chrome: cros_ec_typec: Thunderbolt support")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
 drivers/platform/chrome/cros_typec_altmode.c | 17 +++++++++++++++++
 1 file changed, 17 insertions(+)

diff --git a/drivers/platform/chrome/cros_typec_altmode.c b/drivers/platform/chrome/cros_typec_altmode.c
index a93f80f..4cbfc44 100644
--- a/drivers/platform/chrome/cros_typec_altmode.c
+++ b/drivers/platform/chrome/cros_typec_altmode.c
@@ -37,6 +37,13 @@ struct cros_typec_dp_data {
 	bool pending_status_update;
 };
 
+static void cros_typec_altmode_work_disable(void *data)
+{
+	struct cros_typec_altmode_data *adata = data;
+
+	disable_work_sync(&adata->work);
+}
+
 static void cros_typec_altmode_work(struct work_struct *work)
 {
 	struct cros_typec_altmode_data *data =
@@ -336,6 +343,11 @@ cros_typec_register_displayport(struct cros_typec_port *port,
 
 	adata = &dp_data->adata;
 	INIT_WORK(&adata->work, cros_typec_altmode_work);
+	if (devm_add_action_or_reset(&alt->dev, cros_typec_altmode_work_disable,
+				     adata)) {
+		typec_unregister_altmode(alt);
+		return ERR_PTR(-ENOMEM);
+	}
 	mutex_init(&adata->lock);
 	adata->alt = alt;
 	adata->port = port;
@@ -369,6 +381,11 @@ cros_typec_register_thunderbolt(struct cros_typec_port *port,
 	}
 
 	INIT_WORK(&adata->work, cros_typec_altmode_work);
+	if (devm_add_action_or_reset(&alt->dev, cros_typec_altmode_work_disable,
+				     adata)) {
+		typec_unregister_altmode(alt);
+		return ERR_PTR(-ENOMEM);
+	}
 	mutex_init(&adata->lock);
 	adata->alt = alt;
 	adata->port = port;
-- 
2.43.0


