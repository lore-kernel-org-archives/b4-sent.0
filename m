From: Erik Peterson <emcp@enser.io>
Date: Tue, 22 Dec 2026 23:56:35 +0000
Subject: [PATCH] Bluetooth: btsdio: Do not bind to non-removable
 BCM4335/4339
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-b4-btsdio-bcm4335-v1-1-150cc624a624@enser.io>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/zWOTQ6CMBCFr0K6dqJtAYlXIS46ZZQxsZhONRjC3
 WU0Lr+X97cYocwk5lQtJtOLhae0gd1VJo4hXQl42Ni4g2utcxawBiwy8AQY77X3DeCx6dqmI+u
 8M1vukenC87ezP/9YnnijWLRIHRiEAHNIcVRJcZ9oLvBfUdPIUqb81mfrun4AF2oYsKkAAAA=
X-Change-ID: 20261221-b4-btsdio-bcm4335-b758658e1232
To: Marcel Holtmann <marcel@holtmann.org>, 
 Luiz Augusto von Dentz <luiz.dentz@gmail.com>
Cc: linux-bluetooth@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Erik Peterson <emcp@enser.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797983811; l=1797;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=r5Sw6qadUD3i2UP1tPqEycZbhOKjD0p2MEIrwo0+ygQ=;
 b=UzY8ljhjN33uFS4mQ8yjidc8cjbd5toGj3h2vavIE9q6H7oGqir9pKJw3knl7bjVLpYGI1Ih6
 Ssmp54+Ai72AoekkFXwGORnC7DpTx07enmKfC9LNbPalI/gLwkTXI2p
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The BCM4335/4339 exposes a Bluetooth Type-A function (function 3) on
its SDIO interface. On boards where the chip is soldered down, such as
the LG Nexus 5, Bluetooth is wired to a UART and handled by hci_uart;
the SDIO function is not used.

When btsdio binds to it, the system gets a second, non-working hci
device. btsdio has no PM callbacks either, so on suspend the MMC core
finds a non-removable card with a driver that cannot suspend:

  sdhci_msm f98a4900.mmc: missing suspend/resume ops for non-removable SDIO card

Skip the function for this chip, as is already done for the other
Broadcom chips that use a UART for Bluetooth.

Signed-off-by: Erik Peterson <emcp@enser.io>
---
Tested on an LG Nexus 5 (BCM4339, Bluetooth on the UART) with
next-20261221 plus the pending MSM8974 IOMMU series and other Nexus 5
fixes. Without this patch, btsdio registers a second hci device and every
suspend logs the message above. With it, only the UART device is
registered and the message is gone.
---
 drivers/bluetooth/btsdio.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/drivers/bluetooth/btsdio.c b/drivers/bluetooth/btsdio.c
index a194fc85abfb..20c299a5851c 100644
--- a/drivers/bluetooth/btsdio.c
+++ b/drivers/bluetooth/btsdio.c
@@ -290,6 +290,7 @@ static int btsdio_probe(struct sdio_func *func,
 	if (func->vendor == SDIO_VENDOR_ID_BROADCOM &&
 	    !mmc_card_is_removable(func->card->host)) {
 		switch (func->device) {
+		case SDIO_DEVICE_ID_BROADCOM_4335_4339:
 		case SDIO_DEVICE_ID_BROADCOM_43341:
 		case SDIO_DEVICE_ID_BROADCOM_43430:
 		case SDIO_DEVICE_ID_BROADCOM_4345:

---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261221-b4-btsdio-bcm4335-b758658e1232

Best regards,
--  
Erik Peterson <emcp@enser.io>

