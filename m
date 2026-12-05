From: Zhendong Liu <yzddmr6@gmail.com>
Date: Sat, 05 Dec 2026 18:55:06 +0800
Subject: [PATCH] usb: typec: ucsi: Reset connector state in
 ucsi_unregister()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261205-upstream3-ucsi-unregister-reset-v1-1-201f7b2f4107@gmail.com>
X-B4-Tracking: v=1; b=H4sIAIntE2sC/z2NwQ6CMBBEf4Xs2Y1QAY2/Yjy0dQtrtJLd1pgQ/
 t2Cicc3M3kzg5IwKZyrGYTerPyKBZpdBX60cSDkW2EwtekbU3eYJ01C9nnA7JUxR6GBNZGgkFL
 CY3MKreld1wYDxTIJBf5sD5frjzW7O/m0ateFs0roxEY/rtH/YL8VWR0+OGaFZfkCFIIYfK4AA
 AA=
X-Change-ID: 20261205-upstream3-ucsi-unregister-reset-718f426b54f2
To: Heikki Krogerus <heikki.krogerus@linux.intel.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Guenter Roeck <linux@roeck-us.net>
Cc: Jameson Thies <jthies@google.com>, 
 Vladyslav Tymoshchuk <tvlad744@gmail.com>, 
 Bertrand Jacquin <bertrand@jacquin.bzh>, linux-usb@vger.kernel.org, 
 linux-kernel@vger.kernel.org, stable <stable@kernel.org>, 
 Sashiko <sashiko-bot@kernel.org>, Zhendong Liu <yzddmr6@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796468110; l=4491;
 i=yzddmr6@gmail.com; s=20261028; h=from:subject:message-id;
 bh=IsQUwGHT7213I90VKmugOuDK4U/IrRPUywDD6pLMA18=;
 b=OTzBdzfEBxB+lRzMm/7GsYoAHYR71DljVr/LT1WJHutYOaab+VxSo+vVsF/2OTnmNaXRlGr0a
 8DXTAU1WQddAQ5xrguwpPaIG/rvH71o15fJrYaQhN+APKigaDUjypp7
X-Developer-Key: i=yzddmr6@gmail.com; a=ed25519;
 pk=QLT2mwairk4R38oU379hkHynqjoLrlqd0Cl1ERUqIqY=
X-Endpoint-Received: by B4 Relay for yzddmr6@gmail.com/20261028 with auth_id=1489
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ucsi_unregister() frees the connector array but leaves ucsi->connector
pointing at it and ucsi->ntfy as ucsi_init() set it. When it cancels a
connector change work that has not run yet, it also leaves EVENT_PENDING
set, as only the work acknowledges the change and clears it.

That state outlives the registration. Three drivers unregister and then
register the same struct ucsi again: ucsi_glink when the remote
processor restarts, ucsi_ccg after flashing new firmware, and
ucsi_stm32g0 after a firmware update. The new registration then starts
with:

- A dangling ucsi->connector. If ucsi_init() fails before it publishes
  a new array, for example because the PPM does not come back from the
  reset, the next ucsi_unregister() walks the freed array and frees it
  again. ucsi_resume() and the power debugfs files also dereference it.
- Connector change notifications that look enabled. A connector change
  reported before ucsi_init() has registered the new connectors passes
  the check in ucsi_connector_change() and indexes the freed array.
- EVENT_PENDING possibly still set, so ucsi_connector_change() drops
  every later connector change, including the one that ucsi_init() reads
  from the CCI after it enables the notifications.

Clear ucsi->ntfy before tearing down the connectors, clear EVENT_PENDING
when a connector work is cancelled before it ran, and set
ucsi->connector to NULL once the array is freed, so that a new
registration starts from the same state as the first one.

Notifications that race with ucsi_unregister() itself are not covered.
As before, the glue driver has to stop delivering them before it
unregisters.

This patch was prepared with the help of an AI coding assistant.

Fixes: e32fd989ac1c ("usb: typec: ucsi: ccg: Move to the new API")
Cc: stable <stable@kernel.org>
Reported-by: Sashiko <sashiko-bot@kernel.org>
Closes: https://lore.kernel.org/all/sashiko-outbox-239672@kernel.org/
Closes: https://lore.kernel.org/all/sashiko-outbox-248918@kernel.org/
Signed-off-by: Zhendong Liu <yzddmr6@gmail.com>
---
Found by reading the code, and reported by the Sashiko AI review on two
other UCSI patches (the Closes: links). I have not reproduced the
use-after-free and have no reproducer. Build-tested only:
drivers/usb/typec/ucsi/ with W=1 (arm64, all UCSI glue drivers as
modules) on the base commit below, no new warnings.

This neither depends on nor conflicts with Jameson's "usb: typec: ucsi:
Enable notifications before registering connectors" v2 [1]. With that
patch ucsi_connector_change() checks ucsi->connector, so the NULL store
here is what keeps an early notification out, and clearing ucsi->ntfy
becomes redundant but harmless.

After this patch, a read of the power debugfs files between a new
ucsi_register() and the end of ucsi_init() finds a NULL ucsi->connector
instead of the freed array. Bertrand's pending NULL check [2] covers
that case.

I used an AI coding assistant for this work. It traced the leftover
state through the glue drivers and drafted this patch and changelog. I
have reviewed the change.

[1] https://lore.kernel.org/all/20261204012637.2469388-1-jthies@google.com/
[2] https://lore.kernel.org/all/20261010120357.4937-1-bertrand@jacquin.bzh/
---
 drivers/usb/typec/ucsi/ucsi.c | 8 +++++++-
 1 file changed, 7 insertions(+), 1 deletion(-)

diff --git a/drivers/usb/typec/ucsi/ucsi.c b/drivers/usb/typec/ucsi/ucsi.c
index c605501aac5a..899708dccb62 100644
--- a/drivers/usb/typec/ucsi/ucsi.c
+++ b/drivers/usb/typec/ucsi/ucsi.c
@@ -2436,16 +2436,22 @@ void ucsi_unregister(struct ucsi *ucsi)
 	/* Disable notifications */
 	ucsi->ops->async_control(ucsi, cmd);
 
+	/* Ignore connector changes until ucsi_init() runs again */
+	ucsi->ntfy = 0;
+
 	if (!ucsi->connector)
 		return;
 
 	for (i = 0; i < ucsi->cap.num_connectors; i++) {
-		cancel_work_sync(&ucsi->connector[i].work);
+		/* A cancelled connector change was never acknowledged */
+		if (cancel_work_sync(&ucsi->connector[i].work))
+			clear_bit(EVENT_PENDING, &ucsi->flags);
 		ucsi_unregister_port(&ucsi->connector[i]);
 		lockdep_unregister_key(&ucsi->connector[i].lock_key);
 	}
 
 	kfree(ucsi->connector);
+	ucsi->connector = NULL;
 }
 EXPORT_SYMBOL_GPL(ucsi_unregister);
 

---
base-commit: 8e6abce7f32e9ef6b4300f461cdc004a8997d93e
change-id: 20261205-upstream3-ucsi-unregister-reset-718f426b54f2

Best regards,
--  
Zhendong Liu <yzddmr6@gmail.com>

