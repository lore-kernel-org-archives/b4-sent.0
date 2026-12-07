From: Bin Luo <luob87709@gmail.com>
To: bleung@chromium.org, tzungbi@kernel.org, abhishekpandit@chromium.org
Cc: jthies@google.com, akuchynski@chromium.org, groeck@chromium.org, 
 chrome-platform@lists.linux.dev, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org
Subject: [PATCH 3/3] platform/chrome: cros_ec_typec: disable altmode work
 during partner removal
Date: Mon, 07 Dec 2026 18:54:42 +0800
Message-ID: <20261207105439.380-4-luob87709@gmail.com>
In-Reply-To: <20261207105439.380-1-luob87709@gmail.com>
References: <20261207105439.380-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796640879; l=5042;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=iV4KTgK2IYinIK3FQyXGGbeD17m8Y9pF6XTUET396HE=;
 b=EYdDsT9/BurFnRgPEpHrFpLI7lerkshckIuvPxQLO3a/8dEXy+0zd5r2LCHU86QrkRsL7LdDv
 9OYp+oEjuJHCWG6wU8z22CDPP/TBRuwnP5Pi6MrrKEEfoyB13KvlELK
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

When a Type-C partner is disconnected or ports are unregistered,
cros_typec_remove_partner() -> cros_typec_unregister_altmodes() calls
typec_unregister_altmode() on each partner altmode while the paired
port altmode's cros_typec_altmode_work() may still be queued or running
typec_altmode_vdm() into the partner altmode driver (e.g.
dp_altmode_vdm()).

Because typec_remove() clears adev->ops without waiting for an
in-flight typec_altmode_vdm() and device_del() then releases the
partner altmode's devm-managed driver data (struct dp_altmode),
cros_typec_altmode_work() can race with partner altmode teardown and
trigger a use-after-free in dp_altmode_vdm():

  BUG: KASAN: slab-use-after-free in dp_altmode_vdm+0x312/0x5b0
  Read of size 4 at addr ffff88800a577448 by task kworker/3:2/60
  Workqueue: events cros_typec_altmode_work
  Call Trace:
   dp_altmode_vdm+0x312/0x5b0
   cros_typec_altmode_work+0xd4/0x270
  Allocated by task 66:
   devm_kmalloc+0x74/0x230
   dp_altmode_probe+0x156/0x710

Add cros_typec_altmode_disable_work() and
cros_typec_altmode_enable_work() helpers and bracket partner altmode
unregistration in cros_typec_unregister_altmodes() with them (also
resetting DisplayPort per-partner state). Disabling the port altmode
work item before typec_unregister_altmode() drains any running worker
and prevents partner driver removal from re-queuing it until the
partner altmode is fully unregistered, then re-enables it for future
partners.

Fixes: dbb3fc0ffa95 ("platform/chrome: cros_ec_typec: Displayport support")
Fixes: 3b00be26b16a ("platform/chrome: cros_ec_typec: Thunderbolt support")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
 drivers/platform/chrome/cros_ec_typec.c      |  9 +++++
 drivers/platform/chrome/cros_typec_altmode.c | 38 ++++++++++++++++++++
 drivers/platform/chrome/cros_typec_altmode.h | 15 ++++++++
 3 files changed, 62 insertions(+)

diff --git a/drivers/platform/chrome/cros_ec_typec.c b/drivers/platform/chrome/cros_ec_typec.c
index df502db..bb50b0a 100644
--- a/drivers/platform/chrome/cros_ec_typec.c
+++ b/drivers/platform/chrome/cros_ec_typec.c
@@ -321,8 +321,17 @@ static void cros_typec_unregister_altmodes(struct cros_typec_data *typec, int po
 
 	head = is_partner ? &port->partner_mode_list : &port->plug_mode_list;
 	list_for_each_entry_safe(node, tmp, head, list) {
+		struct typec_altmode *port_amode = NULL;
+
 		list_del(&node->list);
+		if (is_partner) {
+			port_amode = (struct typec_altmode *)
+				typec_altmode_get_partner(node->amode);
+			cros_typec_altmode_disable_work(port_amode);
+		}
 		typec_unregister_altmode(node->amode);
+		if (is_partner)
+			cros_typec_altmode_enable_work(port_amode);
 		devm_kfree(typec->dev, node);
 	}
 }
diff --git a/drivers/platform/chrome/cros_typec_altmode.c b/drivers/platform/chrome/cros_typec_altmode.c
index 4cbfc44..4a565ed 100644
--- a/drivers/platform/chrome/cros_typec_altmode.c
+++ b/drivers/platform/chrome/cros_typec_altmode.c
@@ -289,6 +289,44 @@ static const struct typec_altmode_ops cros_typec_altmode_ops = {
 	.vdm = cros_typec_altmode_vdm,
 };
 
+void cros_typec_altmode_disable_work(struct typec_altmode *altmode)
+{
+	struct cros_typec_altmode_data *adata;
+
+	if (!altmode || altmode->ops != &cros_typec_altmode_ops)
+		return;
+
+	adata = typec_altmode_get_drvdata(altmode);
+	if (!adata)
+		return;
+
+	disable_work_sync(&adata->work);
+
+	if (adata->sid == USB_TYPEC_DP_SID) {
+		struct cros_typec_dp_data *dp_data =
+			container_of(adata, struct cros_typec_dp_data, adata);
+
+		mutex_lock(&adata->lock);
+		dp_data->configured = false;
+		dp_data->pending_status_update = false;
+		mutex_unlock(&adata->lock);
+	}
+}
+
+void cros_typec_altmode_enable_work(struct typec_altmode *altmode)
+{
+	struct cros_typec_altmode_data *adata;
+
+	if (!altmode || altmode->ops != &cros_typec_altmode_ops)
+		return;
+
+	adata = typec_altmode_get_drvdata(altmode);
+	if (!adata)
+		return;
+
+	enable_work(&adata->work);
+}
+
 #if IS_ENABLED(CONFIG_TYPEC_DP_ALTMODE)
 int cros_typec_displayport_status_update(struct typec_altmode *altmode,
 					 struct typec_displayport_data *data)
diff --git a/drivers/platform/chrome/cros_typec_altmode.h b/drivers/platform/chrome/cros_typec_altmode.h
index 3f2aa95..95f130e 100644
--- a/drivers/platform/chrome/cros_typec_altmode.h
+++ b/drivers/platform/chrome/cros_typec_altmode.h
@@ -48,4 +48,19 @@ cros_typec_register_thunderbolt(struct cros_typec_port *port,
 }
 #endif
 
+#if IS_ENABLED(CONFIG_CROS_EC_TYPEC_ALTMODES)
+void cros_typec_altmode_disable_work(struct typec_altmode *altmode);
+void cros_typec_altmode_enable_work(struct typec_altmode *altmode);
+#else
+static inline void
+cros_typec_altmode_disable_work(struct typec_altmode *altmode)
+{
+}
+
+static inline void
+cros_typec_altmode_enable_work(struct typec_altmode *altmode)
+{
+}
+#endif
+
 #endif /* __CROS_TYPEC_ALTMODE_H__ */
-- 
2.43.0


