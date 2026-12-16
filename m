From: Devon Openheim <devopenm@proton.me>
Date: Wed, 16 Dec 2026 04:19:37 +0100
Subject: [PATCH] usb: common: usb-conn-gpio: skip charger registration
 without vbus-gpios
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-b4-usb-conn-gpio-no-vbus-psy-v1-1-6cb77c8cacd5@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMQQrCMBAAv1L27EobYgN+RTxk17WNh6RkbaiU/
 t1EjzMMs4NKDqJw7XbIUoKGFCsMpw549nESDI/KYHozDmYYkSyuSsgpRpyWkDAmLLQqLvpBuvT
 OS2+EnYW6WLI8w/bb3+5/1pVewu/2bAV5FaTsI89NFXe2mNlh83AcXzikvQqgAAAA
X-Change-ID: 20261216-b4-usb-conn-gpio-no-vbus-psy-b507ae02ec74
To: Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: linux-usb@vger.kernel.org, stable@vger.kernel.org, 
 Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797391177; l=2099;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=IeNElC1h8++70ctgS10DfnQ2MW/VP1FArv9u+pJib28=;
 b=jHSYPp7RVwOKU760DwLjk70eQs6WEx1C6QVhT9BeaKZAb8qrZQ1MygKf2THn1x7NVTLOLiT2y
 dlngCGP35elBrVdxGVfVvwceUsOcdvvmqD17jIk7UJKXyEuxJtO3ywt
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When vbus-gpios is omitted (for example, on boards with an ID-only
gpio-usb-b-connector where VBUS is sensed by a separate PMIC charger
driver), usb_conn_detect_cable() falls back to vbus = id. Whenever no
OTG host cable is attached (id == 1), last_role remains USB_ROLE_DEVICE
and the registered usb-charger-N power_supply permanently reports
POWER_SUPPLY_PROP_ONLINE = 1 even when unplugged. This prevents
userspace power managers such as UPower from detecting battery state
and triggering idle suspend.

Skip registering the charger power_supply when info->vbus_gpiod is
absent, and guard power_supply_changed() on info->charger.

Fixes: e3ee0e740c38 ("usb: common: usb-conn-gpio: Register charger")
Cc: stable@vger.kernel.org
Signed-off-by: Devon Openheim <devopenm@proton.me>
---
 drivers/usb/common/usb-conn-gpio.c | 11 +++++++----
 1 file changed, 7 insertions(+), 4 deletions(-)

diff --git a/drivers/usb/common/usb-conn-gpio.c b/drivers/usb/common/usb-conn-gpio.c
index 6850d45c1..00c9329fa 100644
--- a/drivers/usb/common/usb-conn-gpio.c
+++ b/drivers/usb/common/usb-conn-gpio.c
@@ -118,7 +118,8 @@ static void usb_conn_detect_cable(struct work_struct *work)
 		dev_dbg(info->dev, "vbus regulator is %s\n",
 			str_enabled_disabled(regulator_is_enabled(info->vbus)));
 
-	power_supply_changed(info->charger);
+	if (info->charger)
+		power_supply_changed(info->charger);
 }
 
 static void usb_conn_queue_dwork(struct usb_conn_info *info,
@@ -236,9 +237,11 @@ static int usb_conn_probe(struct platform_device *pdev)
 		return dev_err_probe(dev, PTR_ERR(info->role_sw),
 				     "failed to get role switch\n");
 
-	ret = usb_conn_psy_register(info);
-	if (ret)
-		goto put_role_sw;
+	if (info->vbus_gpiod) {
+		ret = usb_conn_psy_register(info);
+		if (ret)
+			goto put_role_sw;
+	}
 
 	if (info->id_gpiod) {
 		info->id_irq = gpiod_to_irq(info->id_gpiod);

---
base-commit: c7e6e95444f8ce006354c276220cbcf1948d086a
change-id: 20261216-b4-usb-conn-gpio-no-vbus-psy-b507ae02ec74

Best regards,
--  
Devon Openheim <devopenm@proton.me>

