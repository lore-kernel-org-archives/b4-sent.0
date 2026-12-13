From: Fernando Victor Oliveira de Araujo <fernando.araujo.057@ufrn.edu.br>
Date: Sun, 13 Dec 2026 18:04:49 -0300
Subject: [PATCH] Bluetooth: btusb: Add URB_ZERO_PACKET quirk for AICSemi
 AIC8800D80
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aic8800-zlp-v1-1-0069d8d1fbb3@ufrn.edu.br>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMTQ5AMBBA4avIrDXpT0i5ili0NRgRpEWEuLti+
 S3euyCgJwxQJhd43CnQPEWINAHXm6lDRk00SC5zIYVihpzWnLNzXJjWhcpUlhtpLcRi8djS8d2
 q+nfY7IBufRdw3w/zj/lPbwAAAA==
X-Change-ID: 20261213-aic8800-zlp-88935356a2bb
To: Marcel Holtmann <marcel@holtmann.org>, 
 Luiz Augusto von Dentz <luiz.dentz@gmail.com>
Cc: linux-bluetooth@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Fernando Victor Oliveira de Araujo <fernando.araujo.057@ufrn.edu.br>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797195888; l=3181;
 i=fernando.araujo.057@ufrn.edu.br; s=20261213; h=from:subject:message-id;
 bh=1N3KGxVRliomvarQl2xepL+QsesQa1KSQPmg0ynSqn0=;
 b=mG9yTlBv8PgrJfZ+Iv4/59DF+wU+5lokX1wOvAMeuhkVW0B+0sXoVTiKumWph1XiejJwDLw2t
 L38lNBfG43hDFXoIVG6mmf9CbG8j/WQYui+3Eob4Uwxr74iSqQB3j7Z
X-Developer-Key: i=fernando.araujo.057@ufrn.edu.br; a=ed25519;
 pk=qMRb1km0b/WU6BH1mubObNpzaZEn/RfSTfV1pPW8MbM=
X-Endpoint-Received: by B4 Relay for fernando.araujo.057@ufrn.edu.br/20261213 with auth_id=1863
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The AICSemi AIC8800D80 USB Bluetooth controller (0xa69c:0x8d85, exposed
after the PCIe Wi-Fi driver loads firmware) uses generic class
0xe0/0x01/0x01 with a 512-byte High-Speed bulk OUT endpoint (0x04).

The controller requires a USB Zero Length Packet (ZLP) to terminate
bulk OUT ACL transfers whose length is an exact multiple of the 512-byte
wMaxPacketSize. Without URB_ZERO_PACKET, sustained variable-length ACL
traffic (such as A2DP AAC playback concurrent with a BR/EDR HID
controller) leaks ACL TX credits until the link stalls and drops:

  Bluetooth: hci0: link tx timeout
  Bluetooth: hci0: killing stalled connection 99:c4:fc:4a:56:55
  Bluetooth: hci0: hardware error 0x00

Add BTUSB_AICSEMI for 0xa69c:0x8d85 and set URB_ZERO_PACKET in
alloc_bulk_urb(), which eliminates the TX timeouts, stalled
connections, and hardware errors under concurrent A2DP AAC and HID
traffic.

T:  Bus=01 Lev=01 Prnt=01 Port=06 Cnt=04 Dev#=  6 Spd=480  MxCh= 0
D:  Ver= 2.00 Cls=e0(wlcon) Sub=01 Prot=01 MxPS=64 #Cfgs=  1
P:  Vendor=a69c ProdID=8d85 Rev=01.00
S:  Manufacturer=AICSemi
S:  Product=AIC 8800D80
S:  SerialNumber=20220103
C:  #Ifs= 2 Cfg#= 1 Atr=80 MxPwr=500mA
I:  If#= 0 Alt= 0 #EPs= 3 Cls=e0(wlcon) Sub=01 Prot=01 Driver=btusb
E:  Ad=04(O) Atr=02(Bulk) MxPS= 512 Ivl=0ms
E:  Ad=83(I) Atr=03(Int.) MxPS=  64 Ivl=125us
E:  Ad=84(I) Atr=02(Bulk) MxPS= 512 Ivl=0ms
I:  If#= 1 Alt= 0 #EPs= 2 Cls=e0(wlcon) Sub=01 Prot=01 Driver=btusb
E:  Ad=05(O) Atr=01(Isoc) MxPS=   0 Ivl=1ms
E:  Ad=85(I) Atr=01(Isoc) MxPS=   0 Ivl=1ms

Signed-off-by: Fernando Victor Oliveira de Araujo <fernando.araujo.057@ufrn.edu.br>
---
 drivers/bluetooth/btusb_main.c | 7 +++++++
 1 file changed, 7 insertions(+)

diff --git a/drivers/bluetooth/btusb_main.c b/drivers/bluetooth/btusb_main.c
index c18844e3c..64e33961b 100644
--- a/drivers/bluetooth/btusb_main.c
+++ b/drivers/bluetooth/btusb_main.c
@@ -70,6 +70,7 @@ static struct usb_driver btusb_driver;
 #define BTUSB_INTEL_NO_WBS_SUPPORT	BIT(26)
 #define BTUSB_ACTIONS_SEMI		BIT(27)
 #define BTUSB_BARROT			BIT(28)
+#define BTUSB_AICSEMI			BIT(29)
 #define BTUSB_QUALCOMM			BIT(30)
 
 static const struct usb_device_id btusb_table[] = {
@@ -947,6 +948,9 @@ static const struct usb_device_id quirks_table[] = {
 	/* Actions Semiconductor ATS2851 based devices */
 	{ USB_DEVICE(0x10d7, 0xb012), .driver_info = BTUSB_ACTIONS_SEMI },
 
+	/* AICSemi AIC8800D80 Bluetooth devices */
+	{ USB_DEVICE(0xa69c, 0x8d85), .driver_info = BTUSB_AICSEMI },
+
 	/* Silicon Wave based devices */
 	{ USB_DEVICE(0x0c10, 0x0000), .driver_info = BTUSB_SWAVE },
 
@@ -2300,6 +2304,9 @@ static struct urb *alloc_bulk_urb(struct hci_dev *hdev, struct sk_buff *skb)
 	usb_fill_bulk_urb(urb, data->udev, pipe,
 			  skb->data, skb->len, btusb_tx_complete, skb);
 
+	if (data->match_id->driver_info & BTUSB_AICSEMI)
+		urb->transfer_flags |= URB_ZERO_PACKET;
+
 	skb->dev = (void *)hdev;
 
 	return urb;

---
base-commit: 683a8aa7362c3f582dae07ffc7ffe2cfe8c6c845
change-id: 20261213-aic8800-zlp-88935356a2bb

Best regards,
--  
Fernando Victor Oliveira de Araujo <fernando.araujo.057@ufrn.edu.br>

