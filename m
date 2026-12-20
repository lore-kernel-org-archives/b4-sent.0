From: Flaviu Tamas <me@flaviutamas.com>
Date: Sun, 20 Dec 2026 17:29:44 -0500
Subject: [PATCH] usb: xhci: Fix USB 2 root port disable
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-b4-xhci-usb2-disable-v1-1-269887b5647f@flaviutamas.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMQQ6CMBBFr0Jm7URoTFO9inHRaad2jFTSAUJCu
 Lugy/fz31tBuQor3JoVKs+i8ik7dKcGQvblyShxZzCtsZ0xLdIFlxwEJyWDUdTTmzGSS45sSu5
 qYVeHykmWX/b++LNO9OIwHq3jQV4ZqfoS8jFNg46VfX/uvRTYti/kemp5mAAAAA==
X-Change-ID: 20261220-b4-xhci-usb2-disable-db8f8b6ff896
To: u-boot@lists.u-boot-project.org
Cc: Bin Meng <bmeng.cn@gmail.com>, 
 Marek Vasut <marek.vasut+usb@mailbox.org>, Tom Rini <trini@konsulko.com>, 
 Flaviu Tamas <me@flaviutamas.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797805785; l=2257;
 i=me@flaviutamas.com; s=uboot; h=from:subject:message-id;
 bh=GHlFdqK1eQGqYe3N3hYkRFJ5mG9RpRpWECfFI7wnsIU=;
 b=jy+IW7zHBf1EHcrq8avYcZuPBUI+Ue95GgQjScYnjFzXTXVYd8EC8QbLnr2TIz85p/LlGWWLY
 6+u8AIFookLCbyhmGMQZ4wW4PzUSU67EXPMtpkTPEwgWcfdQpBt/eYn
X-Developer-Key: i=me@flaviutamas.com; a=ed25519;
 pk=E+RiP065PkYvLT/t/cb0UFAD+xR4Qqcs6OLoYcQXMoc=
X-Endpoint-Received: by B4 Relay for me@flaviutamas.com/uboot with auth_id=1944
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When enumeration fails, usb_hub_port_connect_change() sends
CLEAR_FEATURE(PORT_ENABLE). The xHCI root hub reports success but
leaves the port enabled because it writes zero to PORTSC.PED, a
write-one-to-clear bit (XHCI_PORT_RW1CS in include/usb/xhci.h).

Tested on a MacBook Pro M1 Pro (J314s) with a Raspberry Pi Pico
connected directly to a root port. The Pico firmware deliberately
stalls the configuration descriptor request. With Fedora U-Boot
2026.07, GRUB read PORTSC as 0x603 (connected and enabled). With
only this patch applied, GRUB read 0x6e1 (connected and disabled).

Write one to PED to disable a USB 2 port. A successful reset enables
the port. Reject SET_FEATURE(PORT_ENABLE) as unsupported instead of
writing one to PED and disabling the port.

Leave SuperSpeed ports alone to preserve unplug detection. See
xhci_disable_port() and hub_port_disable() in Linux v6.12.

Signed-off-by: Flaviu Tamas <me@flaviutamas.com>
---
 drivers/usb/host/xhci.c | 9 ++++-----
 1 file changed, 4 insertions(+), 5 deletions(-)

diff --git a/drivers/usb/host/xhci.c b/drivers/usb/host/xhci.c
index c3986dac3e..0c7d78b34e 100644
--- a/drivers/usb/host/xhci.c
+++ b/drivers/usb/host/xhci.c
@@ -1065,10 +1065,6 @@ static int xhci_submit_root(struct usb_device *udev, unsigned long pipe,
 		reg = xhci_readl(status_reg);
 		reg = xhci_port_state_to_neutral(reg);
 		switch (le16_to_cpu(req->value)) {
-		case USB_PORT_FEAT_ENABLE:
-			reg |= PORT_PE;
-			xhci_writel(status_reg, reg);
-			break;
 		case USB_PORT_FEAT_POWER:
 			reg |= PORT_POWER;
 			xhci_writel(status_reg, reg);
@@ -1087,7 +1083,10 @@ static int xhci_submit_root(struct usb_device *udev, unsigned long pipe,
 		reg = xhci_port_state_to_neutral(reg);
 		switch (le16_to_cpu(req->value)) {
 		case USB_PORT_FEAT_ENABLE:
-			reg &= ~PORT_PE;
+			/* PED is write-one-to-disable. Leave USB 3 ports alone. */
+			if (DEV_LOWSPEED(reg) || DEV_FULLSPEED(reg) ||
+			    DEV_HIGHSPEED(reg))
+				reg |= PORT_PE;
 			break;
 		case USB_PORT_FEAT_POWER:
 			reg &= ~PORT_POWER;

---
base-commit: 901903cd41243df6d3c0a724cfe50d504e87ec3b
change-id: 20261220-b4-xhci-usb2-disable-db8f8b6ff896

Best regards,
--  
Flaviu Tamas <me@flaviutamas.com>

