From: Erik Peterson <emcp@enser.io>
Date: Mon, 21 Dec 2026 07:50:04 +0000
Subject: [PATCH v2] nfc: nxp-nci: i2c: Don't treat an interrupt in cold
 mode as a fault
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-b4-nxp-nci-cold-fault-v2-1-017a4c58a2f1@enser.io>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4WPwQ6CMBBEf4X07KqthKIn/8NwaMtW1pCWtEAwh
 H+3Re/e9m1mZ2dWFjEQRnYrVhZwpkjeJRCHgplOuScCtYmZOIuKcyFAl+CWAZwhML5vwaqpH0H
 W1uJVSqlVxdLtENDSsvs+mi/HSb/QjNksK7SKCDooZ7q8ynhyuIzw+3TOoo7i6MN7TzfzbPYvy
 MyBp7GVdWnkxVi8o0sVj+RZs23bBzZzTGrwAAAA
X-Change-ID: 20261122-b4-nxp-nci-cold-fault-78ffe9777ba6
To: David Heidelberg <david@ixit.cz>
Cc: oe-linux-nfc@lists.linux.dev, linux-kernel@vger.kernel.org, 
 =?utf-8?q?Cl=C3=A9ment_Perrochaud?= <clement.perrochaud@nxp.com>, 
 Samuel Ortiz <sameo@linux.intel.com>, Lefteris Iliadis <me@lefteros.com>, 
 Erik Peterson <emcp@enser.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797839410; l=2865;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=9s6eV7K9mUBGYy3P00XyIvZ9ZB1C8ecIVKS/t6TPo3k=;
 b=kGQ1YJjwRAgBqt1zqcz/WqN/a9+OpfUkDsV75bqnLJMeH168bEKssUtcFxvAZw2Nx4LqbiLt+
 6hAQziQtavQD0Mx23Y1BGbjJhhERGCr3ZWgo6p0rAf+8jn5gPd133mZ
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On a OnePlus 6T (PN553) the NFC controller powers up once after boot
and never again. Each power-down logs a read error, and every later
power-up times out:

  nxp-nci_i2c 3-0028: NFC: Read failed with error -121
  nci: __nci_request: wait_for_completion_interruptible_timeout failed 0

nxp_nci_close() holds info_lock while it drops EN and sets the mode to
COLD, and the IRQ thread takes the same lock, so an interrupt raised as
the controller goes into reset is handled after close() returns, in
COLD mode. There the IRQ thread sets r = -EREMOTEIO and records it in
hard_fault. set_mode() clears hard_fault only on the way into COLD,
which has already happened, so the next power-up starts with the fault
set: nxp_nci_i2c_write() returns it for CORE_RESET without touching the
bus, and the request times out.

The controller has nothing to send while it is held in reset, so ignore
an interrupt taken in COLD mode instead of recording a fault.

Tested on the OnePlus 6T on v7.4-rc3: five NFC_CMD_DEV_UP and
DEV_DOWN cycles over netlink all succeed, with no read errors. Without
the patch, every power-up after the first times out.

The code and this changelog were prepared with the help of an AI coding
assistant. The submitter has reviewed both and takes responsibility for
them.

Fixes: 6be88670fc59 ("NFC: nxp-nci_i2c: Add I2C support to NXP NCI driver")
Signed-off-by: Erik Peterson <emcp@enser.io>
---
Changes in v2:
- Drop the set_mode() hunk: entering COLD already clears hard_fault and every path into
  NCI or FW mode starts from COLD, so it changed nothing
- New subject
- Sent under my real name; v1 went out as EMCP333 (David)
- Link to v1: https://lore.kernel.org/r/20261122-b4-nxp-nci-cold-fault-v1-1-fad784c73cfe@enser.io

Lefteris Iliadis posted the same change on 2026-12-13, after v1 of this
patch: https://lore.kernel.org/r/20261213071714.2125638-1-me@lefteros.com
Either version fixes the latched fault; I am happy with whichever the
maintainers prefer.
---
 drivers/nfc/nxp-nci/i2c.c | 7 +++++--
 1 file changed, 5 insertions(+), 2 deletions(-)

diff --git a/drivers/nfc/nxp-nci/i2c.c b/drivers/nfc/nxp-nci/i2c.c
index 9eec67c10934..2e6516004501 100644
--- a/drivers/nfc/nxp-nci/i2c.c
+++ b/drivers/nfc/nxp-nci/i2c.c
@@ -222,8 +222,11 @@ static irqreturn_t nxp_nci_i2c_irq_thread_fn(int irq, void *phy_id)
 		r = nxp_nci_i2c_fw_read(phy, &skb);
 		break;
 	case NXP_NCI_MODE_COLD:
-		r = -EREMOTEIO;
-		break;
+		/*
+		 * The controller is held in reset and has nothing to send.
+		 * Do not record the interrupt seen as EN drops as a fault.
+		 */
+		goto exit_irq_handled;
 	}
 
 	if (r == -EREMOTEIO) {

---
base-commit: 909ef7a9a30fa139e69e555e3606680f5cca7726
change-id: 20261122-b4-nxp-nci-cold-fault-78ffe9777ba6

Best regards,
--  
Erik Peterson <emcp@enser.io>

