From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Sun, 29 Nov 2026 11:28:58 +0400
Subject: [PATCH] power: reset: ocelot: Use
 devm_register_sys_off_handler(RESTART)
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261129-s2p-d73-v1-1-310b3713d28e@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ5AMBCF4avIrDXRkjZ1FbFQHYwF0kEkjbsrl
 l/yvxeBMRAy1FmEgCcxrUuCzDPop24ZUZBPBlUoLaWygtUmvCmFs8ZZ7SurTQWp3gIOdH1PTfu
 bDzdjv79zuO8HzhyI2WsAAAA=
X-Change-ID: 20261129-s2p-d73-b97b96d49674
To: Sebastian Reichel <sre@kernel.org>, 
 Alexandre Belloni <alexandre.belloni@bootlin.com>
Cc: linux-pm@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795937339; l=2659;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=Y+TOvPu991OAVpfzHokWVN51AyRh03sPrto/pOB1xLk=;
 b=mtHI1JsEdfSl//XNbpibeF8WqsvFySGQihk4LwsNllUrb3zEpHTKvKLkf/GSZXeDgXLOwxWn0
 /J70soQaf77Dveq+PJFMTNlXMM17qoLY9pMLoy3hm7q2AulkBow10FI
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver registers its restart handler with register_restart_handler()
but never unregisters it: there is no remove callback and the notifier
block lives in the devm-allocated context. The driver does not set
suppress_bind_attrs, so after an unbind through sysfs the freed notifier
stays on the restart chain and the next reboot calls into freed memory.

Use the device-managed registration, which drops the handler when the
driver is unbound. The priority of 192 is kept.

Fixes: 6ab739bc1d00 ("power: reset: Add a driver for the Microsemi Ocelot reset")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
Found by checks derived from the spec2patch kernel API specifications,
with the help of an AI coding assistant (Claude); I reviewed the
analysis and the fix.
---
 drivers/power/reset/ocelot-reset.c | 15 +++++----------
 1 file changed, 5 insertions(+), 10 deletions(-)

diff --git a/drivers/power/reset/ocelot-reset.c b/drivers/power/reset/ocelot-reset.c
index 0acfa63b6b5d..f930651b6f35 100644
--- a/drivers/power/reset/ocelot-reset.c
+++ b/drivers/power/reset/ocelot-reset.c
@@ -25,7 +25,6 @@ struct ocelot_reset_context {
 	void __iomem *base;
 	struct regmap *cpu_ctrl;
 	const struct reset_props *props;
-	struct notifier_block restart_handler;
 };
 
 #define BIT_OFF_INVALID				32
@@ -38,12 +37,9 @@ struct ocelot_reset_context {
 #define IF_SI_OWNER_SIBM			1
 #define IF_SI_OWNER_SIMC			2
 
-static int ocelot_restart_handle(struct notifier_block *this,
-				 unsigned long mode, void *cmd)
+static int ocelot_restart_handle(struct sys_off_data *data)
 {
-	struct ocelot_reset_context *ctx = container_of(this, struct
-							ocelot_reset_context,
-							restart_handler);
+	struct ocelot_reset_context *ctx = data->cb_data;
 	u32 if_si_owner_bit = ctx->props->if_si_owner_bit;
 
 	/* Make sure the core is not protected from reset */
@@ -87,11 +83,10 @@ static int ocelot_reset_probe(struct platform_device *pdev)
 		return PTR_ERR(ctx->cpu_ctrl);
 	}
 
-	ctx->restart_handler.notifier_call = ocelot_restart_handle;
-	ctx->restart_handler.priority = 192;
-	err = register_restart_handler(&ctx->restart_handler);
+	err = devm_register_sys_off_handler(dev, SYS_OFF_MODE_RESTART, 192,
+					    ocelot_restart_handle, ctx);
 	if (err)
-		dev_err(dev, "can't register restart notifier (err=%d)\n", err);
+		dev_err(dev, "can't register restart handler (err=%d)\n", err);
 
 	return err;
 }

---
base-commit: 25faec9ce61c01fb45abf812a222c5b43c3cd5c5
change-id: 20261129-s2p-d73-b97b96d49674

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

