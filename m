From: =?utf-8?q?Yannick_Vo=C3=9Fen?= <Y.Vossen@beckhoff.com>
Date: Mon, 30 Nov 2026 15:07:48 +0100
Subject: [PATCH] i2c: piix4: Reset AMD FCH SMBus controller when HOST_BUSY
 is stuck
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261130-piix4-fch-reset-v1-1-b19497ed5514@beckhoff.com>
X-B4-Tracking: v=1; b=H4sIADODDWsC/yXMMQqDQBBG4avI1BnY3ahIrhJS6PgbJ4XKjgZBv
 Lurll/x3kaGqDB6ZRtF/NV0HBL8IyPp6+EL1jaZggul90/Hk+qacyc9RxhmLhvJXYXCS6gpVVN
 Ep+t1fH9u29L8IPO5oX0/ALqPSRRzAAAA
X-Change-ID: 20261130-piix4-fch-reset-6bc408e51c2a
To: Jean Delvare <jdelvare@suse.com>, Andi Shyti <andi.shyti@kernel.org>
Cc: linux-i2c@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Shyam Sundar S K <Shyam-sundar.S-k@amd.com>, 
 Mario Limonciello <superm1@kernel.org>, stable@vger.kernel.org, 
 =?utf-8?q?Yannick_Vo=C3=9Fen?= <Y.Vossen@beckhoff.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796047677; l=5038;
 i=Y.Vossen@beckhoff.com; s=20261130; h=from:subject:message-id;
 bh=cgskQWKouhMx+4mGTx3HqW6AVgIKP52r3Ycb86JeewQ=;
 b=smbT4+hY9p4J6iK5TeE40w0MI6AGP2Lo7hBF5BqWezR6LHKZBdF13XjHsg2DZgWoeNjfF24+N
 f4O6Yn/QoK5AXBBwgatvhc74yLMwlUA1K1t/mf9u7WDJFtP/vc+ONZF
X-Developer-Key: i=Y.Vossen@beckhoff.com; a=ed25519;
 pk=qE5YaSoYGWOdoC4hSfo47yB8LFdvfHi58cFb99t/i6s=
X-Endpoint-Received: by B4 Relay for Y.Vossen@beckhoff.com/20261130 with auth_id=1693
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On AMD KERNCZ FCH SMBus controllers, HOST_BUSY can remain set after a
transaction collided with another bus master. Clearing the status
register does not recover the controller, so all following
transactions fail with -EBUSY until the next reboot.

The FCH host control register provides a controller reset in bit 7.
Use it when a transaction failed and HOST_BUSY is still set, while the
SMBus semaphore is held and the port is still selected. Restrict this
to the KERNCZ main SMBus controller, since bit 7 is reserved on PIIX4
and has a different meaning on the ASF controller. The reset is only
issued in this error case and holds the semaphore for at most 10 ms.

Tested on a Beckhoff CX20x3 (AMD Ryzen Embedded V1202B, FCH SMBus
[1022:790b] rev 0x61) with a second SMBus master on the same bus that
sends a transaction every few milliseconds. Without this patch, the
first collision (presumably arbitration loss) leaves HOST_BUSY set and
the bus unusable until reboot. With this patch the controller is
reset and subsequent transactions succeed.

Cc: stable@vger.kernel.org
Signed-off-by: Yannick Voßen <Y.Vossen@beckhoff.com>
---
On boards with an additional SMBus master on the same bus, the AMD FCH
host controller can end up with HOST_BUSY stuck after a collision. The
hang is sporadic: it may not show up for hours, or it may happen within
minutes. Once it does, the bus stays unusable until reboot, so Cc
stable for boards that already ship with such a setup.

There is no Fixes: tag, as the driver never had a recovery path for
this condition.

It would be great if someone at AMD could confirm that bit 7 is a
full controller reset on KERNCZ FCH and whether it affects any other
SMBus/ASF state.
---
 drivers/i2c/busses/i2c-piix4.c | 47 ++++++++++++++++++++++++++++++++++++++++++
 1 file changed, 47 insertions(+)

diff --git a/drivers/i2c/busses/i2c-piix4.c b/drivers/i2c/busses/i2c-piix4.c
index 7b6a4e201be4..f32f5ba8df22 100644
--- a/drivers/i2c/busses/i2c-piix4.c
+++ b/drivers/i2c/busses/i2c-piix4.c
@@ -34,6 +34,7 @@
 #include <linux/dmi.h>
 #include <linux/acpi.h>
 #include <linux/io.h>
+#include <linux/iopoll.h>
 #include <linux/platform_data/x86/amd-fch.h>
 
 #include "i2c-piix4.h"
@@ -153,6 +154,7 @@ struct i2c_piix4_adapdata {
 	/* SB800 */
 	bool sb800_main;
 	bool notify_imc;
+	bool fch_reset;
 	u8 port;		/* Port number, shifted */
 	struct sb800_mmio_cfg mmio_cfg;
 };
@@ -769,6 +771,43 @@ int piix4_sb800_port_sel(u8 port, struct sb800_mmio_cfg *mmio_cfg)
 }
 EXPORT_SYMBOL_NS_GPL(piix4_sb800_port_sel, "PIIX4_SMBUS");
 
+/*
+ * HOST_BUSY can get stuck on AMD FCH SMBus controllers, e.g. after a
+ * collision with another bus master. Clearing the status register does
+ * not recover from this, only a controller reset does.
+ */
+static void piix4_fch_reset(struct i2c_adapter *adap,
+			    unsigned short piix4_smba)
+{
+	int ret;
+	u8 sts;
+
+	dev_warn_ratelimited(&adap->dev,
+			     "SMBus host stuck busy, resetting controller\n");
+
+	/*
+	 * Bit 7 resets the controller. This is only valid on the AMD FCH main
+	 * SMBus controller: the bit is reserved on PIIX4 and means DataEn on
+	 * the AMD ASF controller.
+	 */
+	outb_p(0x80, SMBHSTCNT);
+
+	/*
+	 * The reset does not generate bus traffic and is expected to complete
+	 * within microseconds, no value is documented. 10 ms is a generous
+	 * upper bound that keeps the time the SMBus semaphore is held short.
+	 */
+	ret = read_poll_timeout(inb_p, sts, !(sts & 0x01),
+				100, 10 * USEC_PER_MSEC, false, SMBHSTSTS);
+	outb_p(0, SMBHSTCNT);
+	outb_p(inb_p(SMBHSTSTS), SMBHSTSTS);
+
+	if (ret)
+		dev_err_ratelimited(&adap->dev,
+				    "SMBus controller reset failed (%02x)\n",
+				    inb_p(SMBHSTSTS));
+}
+
 /*
  * Handles access to multiple SMBus ports on the SB800.
  * The port is selected by bits 2:1 of the smb_en register (0x2c).
@@ -850,6 +889,11 @@ static s32 piix4_access_sb800(struct i2c_adapter *adap, u16 addr,
 	retval = piix4_access(adap, addr, flags, read_write,
 			      command, size, data);
 
+	/* Recover while we still own the semaphore and the port is selected */
+	if (retval && adapdata->fch_reset &&
+	    (inb_p(SMBHSTSTS) & 0x01))
+		piix4_fch_reset(adap, piix4_smba);
+
 	piix4_sb800_port_sel(prev_port, &adapdata->mmio_cfg);
 
 	/* Release the semaphore */
@@ -942,6 +986,9 @@ static int piix4_add_adapter(struct pci_dev *dev, unsigned short smba,
 	adapdata->sb800_main = sb800_main;
 	adapdata->port = port << piix4_port_shift_sb800;
 	adapdata->notify_imc = notify_imc;
+	adapdata->fch_reset = sb800_main &&
+			      dev->vendor == PCI_VENDOR_ID_AMD &&
+			      dev->device == PCI_DEVICE_ID_AMD_KERNCZ_SMBUS;
 
 	/* set up the sysfs linkage to our parent device */
 	adap->dev.parent = &dev->dev;

---
base-commit: 04e9bf1648f846976b543e91c1838a712433772a
change-id: 20261130-piix4-fch-reset-6bc408e51c2a

Best regards,
--  
Yannick Voßen <Y.Vossen@beckhoff.com>

