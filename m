From: Petr Hodina <petr.hodina@protonmail.com>
Date: Mon, 28 Dec 2026 17:41:19 +0100
Subject: [PATCH] nfc: nxp-nci: do not latch a hard fault on an interrupt in
 COLD mode
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261228-b4-nxp-nci-clear-fault-v1-1-9ade9951dab8@protonmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDMBBA0avIrB2IMXXRq4iLZJy0UySVREWQ3
 N2oy7f4/4DEUTjBuzog8iZJ/qGgqSugrw0fRhmLQSvdNVq36AyGfcZAgjSxjejtOi2oOlZklfH
 0clDiObKX/R73w+O0uh/Tct0g5xO9GCczegAAAA==
X-Change-ID: 20261223-b4-nxp-nci-clear-fault-06e0ca04fc5b
To: David Heidelberg <david@ixit.cz>, 
 =?utf-8?q?Guido_G=C3=BCnther?= <agx@sigxcpu.org>, 
 Samuel Ortiz <sameo@linux.intel.com>, 
 =?utf-8?q?Cl=C3=A9ment_Perrochaud?= <clement.perrochaud@nxp.com>
Cc: oe-linux-nfc@lists.linux.dev, Petr Hodina <petr.hodina@protonmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798476086; l=2061;
 i=petr.hodina@protonmail.com; s=20260107; h=from:subject:message-id;
 bh=Zk0BE5sxEndxPu0/1oeax6DBCrzKVK+D8j3iDvAN/tE=;
 b=p+iUNEPx4mqlE/tQjUWAQtTF9COohnOoUqy5yH4HGxfW2HMRMpI9PDsxF66Htl1sFAGjeqSr3
 CNRSEsus4TCBoaIZ23nXOreWAP7oz0Wz8nzUb7tDoQMl5ReQ6ESqDk5
X-Developer-Key: i=petr.hodina@protonmail.com; a=ed25519;
 pk=3QaVc6AaAu1IsyyH86+LIOOFhD7kCws8Xhe+wwyE7Bg=
X-Endpoint-Received: by B4 Relay for petr.hodina@protonmail.com/20260107 with auth_id=594
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

nxp_nci_close() powers the controller down and sets the mode to COLD
under info_lock. An interrupt that was already pending when the
controller was powered down is then handled in COLD mode. The handler
treats it as a failed read, returns -EREMOTEIO and stores it in
phy->hard_fault.

There is nothing to read from a powered down controller, so an interrupt
in COLD mode is not a hardware fault. Ignore it instead of latching an
error.

Fixes: 6be88670fc59 ("NFC: nxp-nci_i2c: Add I2C support to NXP NCI driver")
Signed-off-by: Petr Hodina <petr.hodina@protonmail.com>
---
On the OnePlus 6 (NXP PN553) switching the NFC adapter off and on again
from userspace fails on the second power up and only unbinding and
binding the driver recovers it.

The cause is an interrupt that is still pending when nxp_nci_close()
powers the controller down. It is handled in COLD mode where the
handler pretends the read failed with -EREMOTEIO and latches it in
phy->hard_fault.

Ignore interrupts in COLD mode instead which avoids the stale fault
in the first place and does not rely on the ordering
between the stale interrupt and the next open().
---
 drivers/nfc/nxp-nci/i2c.c | 8 ++++++--
 1 file changed, 6 insertions(+), 2 deletions(-)

diff --git a/drivers/nfc/nxp-nci/i2c.c b/drivers/nfc/nxp-nci/i2c.c
index 9eec67c10934..e119f4497ab2 100644
--- a/drivers/nfc/nxp-nci/i2c.c
+++ b/drivers/nfc/nxp-nci/i2c.c
@@ -222,8 +222,12 @@ static irqreturn_t nxp_nci_i2c_irq_thread_fn(int irq, void *phy_id)
 		r = nxp_nci_i2c_fw_read(phy, &skb);
 		break;
 	case NXP_NCI_MODE_COLD:
-		r = -EREMOTEIO;
-		break;
+		/*
+		 * The controller is powered down, so there is nothing to
+		 * read. An interrupt that was already pending when it was
+		 * powered down is not a hardware fault.
+		 */
+		goto exit_irq_handled;
 	}
 
 	if (r == -EREMOTEIO) {

---
base-commit: 1c7085b7b1c1af7a491a7c8275f02acb853e4045
change-id: 20261223-b4-nxp-nci-clear-fault-06e0ca04fc5b

Best regards,
--  
Petr Hodina <petr.hodina@protonmail.com>

