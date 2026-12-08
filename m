From: Zhongyuan Zhang <zhongyuan026@gmail.com>
Date: Tue, 08 Dec 2026 19:41:42 +0100
Subject: [PATCH] Bluetooth: hci_sync: Reprogram the public address after
 every setup
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-upstream-bt-public-addr-v1-1-f52caa314682@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMywrCMBBFf6XM2sE0lCD+irjIY2ojNoaZRAql/
 26iy3O55+wgxJEErsMOTJ8o8Z0ajKcB/GLTgzCGxqCVNqNWF6xZCpNd0RXM1b2iRxsCo5mCmye
 vPBkFzc5Mc9x+5dv9z1Ldk3zpuf5wVggd2+SXPiXaynm1UojhOL6kSdV3mQAAAA==
X-Change-ID: 20261208-upstream-bt-public-addr-64dbf4c0ce60
To: Marcel Holtmann <marcel@holtmann.org>, 
 Luiz Augusto von Dentz <luiz.dentz@gmail.com>
Cc: linux-bluetooth@vger.kernel.org, 
 Zhongyuan Zhang <zhongyuan026@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796755304; l=4164;
 i=zhongyuan026@gmail.com; s=20261204; h=from:subject:message-id;
 bh=sKQJH6wGppX3ABK1BWnu8DXnqTCumInQgCpdPhWUd6o=;
 b=Gt/PE04so6m2oLnDU7j32xEIHrJtqRUZgJsyLM4ALkHBMypXNLMWZLYYv4FZZrr82TT5GnXBh
 +p0j3IfcBBaDBzjm8b5Ff+fX+yNY+0TK8ocgt825Iy3w8zVvjTBeOUP
X-Developer-Key: i=zhongyuan026@gmail.com; a=ed25519;
 pk=LXUzJruFhHk72kGUipnMzWjZmowP81WocjfgTfEt5CU=
X-Endpoint-Received: by B4 Relay for zhongyuan026@gmail.com/20261204 with auth_id=1741
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A public address set through mgmt (MGMT_OP_SET_PUBLIC_ADDRESS) is
programmed into the controller by hci_dev_setup_sync() only when the
transport driver marked the controller's own address as invalid
(HCI_QUIRK_INVALID_BDADDR or HCI_QUIRK_USE_BDADDR_PROPERTY).

Controllers with HCI_QUIRK_NON_PERSISTENT_SETUP run their setup again at
every power on, and the QCA WCN chips reload their firmware there. When
the firmware's default address is not one that the driver flags as
invalid, every later power cycle (rfkill, a desktop toggling Bluetooth,
suspend) silently brings back the default address, while hdev->public_addr
still holds the configured one. Bonded LE devices then reconnect to an
address that bluetoothd does not listen on: the ATT channel is never
picked up, and the link is dropped as idle every two seconds.

Also program hdev->public_addr after every setup of a controller with
non-persistent setup, so the configured address survives power cycles.

Tested on the Xiaomi 13 Ultra (SM8550, WCN7850 over UART; v7.4-rc5 with
out-of-tree board support, hci_dev_setup_sync() is unchanged in
linux-next), with the address set from userspace through mgmt: without
this change the controller is back on its firmware default address
00:00:00:00:5A:AD after a Bluetooth off/on; with it the configured
address is kept across Bluetooth off/on and suspend.

Assisted-by: Claude:claude-opus-5-5
Signed-off-by: Zhongyuan Zhang <zhongyuan026@gmail.com>
---
Note for reviewers: on this board the WCN7850 firmware's default address
(00:00:00:00:5A:AD) is not the NVM's, so qca_check_bdaddr() does not set
HCI_QUIRK_USE_BDADDR_PROPERTY and the controller comes up configured with
the default address. Userspace then sets the board's address through mgmt
(btmgmt public-addr). That works until the next power cycle; this patch
makes the core reapply it after each non-persistent setup instead of
relying on a driver quirk. Happy to look at a driver-side fix instead if
that is preferred.

Test on the phone, same kernel with and without this patch, address set
at boot with "btmgmt public-addr", then read back with "btmgmt info"
after each step, btmon recording:

                           without      with
  after boot               configured   configured
  btmgmt power off/on      5A:AD        configured
  rfkill block/unblock     5A:AD        configured
  15 s s2idle suspend      5A:AD        configured

btmon shows the firmware reloaded (HCI Reset) at each power on in both
cases; with the patch each reload is followed by the QCA write address
vendor command (0xfc14), without it there is none.

I looked at covering this in mgmt-tester: hci_vhci has
HCI_QUIRK_NON_PERSISTENT_SETUP but no set_bdaddr callback, so Set Public
Address is not supported there and the path cannot be reached without
adding address programming to vhci and the emulator first. I can do that
as a follow-up if you want a test for it.
---
 net/bluetooth/hci_sync.c | 9 ++++++++-
 1 file changed, 8 insertions(+), 1 deletion(-)

diff --git a/net/bluetooth/hci_sync.c b/net/bluetooth/hci_sync.c
index c76ae0c5a2c1..26af979be4e0 100644
--- a/net/bluetooth/hci_sync.c
+++ b/net/bluetooth/hci_sync.c
@@ -5978,7 +5978,14 @@ static int hci_dev_setup_sync(struct hci_dev *hdev)
 		    !bacmp(&hdev->public_addr, BDADDR_ANY))
 			hci_dev_get_bd_addr_from_property(hdev);
 
-		if (invalid_bdaddr && bacmp(&hdev->public_addr, BDADDR_ANY) &&
+		/* A controller with non-persistent setup (e.g. QCA WCN
+		 * chips, which reload their firmware at every power on)
+		 * forgets a public address configured through mgmt: program
+		 * it again after every setup, not only after the first one.
+		 */
+		if ((invalid_bdaddr ||
+		     hci_test_quirk(hdev, HCI_QUIRK_NON_PERSISTENT_SETUP)) &&
+		    bacmp(&hdev->public_addr, BDADDR_ANY) &&
 		    hdev->set_bdaddr) {
 			ret = hdev->set_bdaddr(hdev, &hdev->public_addr);
 			if (!ret)

---
base-commit: 065bc586f60ad077f3887e9d1ebf3b8b9600aecf
change-id: 20261208-upstream-bt-public-addr-64dbf4c0ce60

Best regards,
--  
Zhongyuan Zhang <zhongyuan026@gmail.com>

