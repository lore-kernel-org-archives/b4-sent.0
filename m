From: Thomas Breitner <mail@thms.de>
Date: Thu, 17 Dec 2026 22:47:21 +0100
Subject: [PATCH net-next] r8152: Add MAC passthrough support for RTL8156
 behind Lenovo hubs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-r8152-rtl8156-macpassthru-v1-1-91a888678c7e@thms.de>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMQQrCMBBFr1Jm7YBJSCpeRVzEdGIjGsvMtBRK7
 27U1efxeW8DIS4kcO42YFqKlHdtYA4dpDHWO2EZGoM92mCs8cgn4y2yPtsGfMU0RREdecbeDS7
 H3PvgMjR/Yspl/bUvUEmx0qpw/T8y3x6U9JuGff8Aw3jMZ4cAAAA=
X-Change-ID: 20261215-r8152-rtl8156-macpassthru-73d3faf7563f
To: Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: Hayes Wang <hayeswang@realtek.com>, 
 Chih Kai Hsu <hsu.chih.kai@realtek.com>, 
 Birger Koblitz <mail@birger-koblitz.de>, linux-usb@vger.kernel.org, 
 netdev@vger.kernel.org, Thomas Breitner <mail@thms.de>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797544058; l=2233;
 i=mail@thms.de; s=20261217; h=from:subject:message-id;
 bh=SUJl94bcfduqYQarC6PkvP+jsC3398vynaDVwlDn2r8=;
 b=bxbpohyzM6BM3U9yw0zlnmQyKbMDROfrR3ZSG3CMBkJz1cvsfKniOXBGgMRLCCXYzGrVpPoRE
 CBPJRPrYOB8CYEjcflWMudScsw5gQLILKLE1CJbGKC4At7zahCLRM8x
X-Developer-Key: i=mail@thms.de; a=ed25519;
 pk=hGg8H6ZWXKKuBX+x0iKsdlGJrd59qzgOMbuffAnV800=
X-Endpoint-Received: by B4 Relay for mail@thms.de/20261217 with auth_id=1916
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Lenovo ThinkVision P32UD-40 monitor has a built-in dock with a
Realtek RTL8156B Ethernet controller (0bda:8156) behind a Lenovo USB
hub (17ef:10ec). MAC address passthrough does not work with it: the
port keeps its own MAC address instead of using the laptop's address
from ACPI (\MACA), even with MAC address passthrough enabled in
BIOS/UEFI.

For Realtek devices behind a Lenovo hub,
rtl8152_supports_lenovo_macpassthru() currently only matches product ID
0x8153. This check was added in commit f01cdcf891a5 ("net: usb: r8152:
Add in new Devices that are supported for Mac-Passthru").

Add product ID 0x8156 to rtl8152_supports_lenovo_macpassthru() to
extend the existing Lenovo MAC passthrough check to RTL8156 devices.
As with 0x8153, this also affects standalone RTL8156 USB adapters
plugged into a Lenovo hub: they then use the laptop's MAC address
instead of their own.

Observed in daily use after replacing a ThinkVision P32P-30 with the
P32UD-40. Tested on a ThinkPad X1 Carbon Gen 14 with the P32UD-40 using
the net-next r8152 driver (2026-12-17) built against a 7.4-rc6 kernel:
passthrough works on driver load, after replugging the dock, and across
suspend and resume. With the 7.4-rc6 driver and the same change, it
also works across a reboot.

AI (Claude, Gemini) assisted in locating the missing ID, drafting the
change and this commit message, and preparing the test build. I
reviewed the code and commit message and performed all hardware tests.

Signed-off-by: Thomas Breitner <mail@thms.de>
---
 drivers/net/usb/r8152.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/drivers/net/usb/r8152.c b/drivers/net/usb/r8152.c
index b9817055f450..2e1f86f87b3f 100644
--- a/drivers/net/usb/r8152.c
+++ b/drivers/net/usb/r8152.c
@@ -10105,6 +10105,7 @@ static bool rtl8152_supports_lenovo_macpassthru(struct usb_device *udev)
 	} else if (vendor_id == VENDOR_ID_REALTEK && parent_vendor_id == VENDOR_ID_LENOVO) {
 		switch (product_id) {
 		case 0x8153:
+		case 0x8156:
 			return 1;
 		}
 	}

---
base-commit: 06497eda6e95608178ea0fa6a64214e4936ebee2
change-id: 20261215-r8152-rtl8156-macpassthru-73d3faf7563f

Best regards,
--  
Thomas Breitner <mail@thms.de>

