From: Yash Rachamalla <rshailu.yash@gmail.com>
Date: Tue, 29 Dec 2026 19:49:52 -0500
Subject: [PATCH] i2c: piix4: Serialize with Gigabyte GSA1 firmware via its
 ACPI mutex
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-master-v1-1-8815c7c3e4c6@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIyNL3dzE4pLUIt20REOz5FRDC+MkkxQloOKCotS0zAqwQdGxEH5xaVJ
 WanIJSLdSbS0ApAjVPWoAAAA=
X-Change-ID: 20261229-master-fa16ce183b4d
To: Jean Delvare <jdelvare@suse.com>, Andi Shyti <andi.shyti@kernel.org>
Cc: linux-i2c@vger.kernel.org, Yash Rachamalla <rshailu.yash@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=4692;
 i=rshailu.yash@gmail.com; h=from:subject:message-id;
 bh=X9/a6XqHRnRtbLA4wz2LBwPH11wcAuwxZ53G5/N6Aps=;
 b=owGbwMvMwCW2rTjtme/7pEzG02pJDNkmoQYG3pfD3hiKTdj7RVZQK+GhwbtyvfC5HU/ZEru/f
 jlnE5jaUcrCIMbFICumyDL7hrqaVF2uad3u1ftg5rAygQxh4OIUgIm8PcvwP/nh+RN7nuy26Jx/
 0yl+tkm91563wRFZTf5FTXcfaaYz3WD4xXxeMN0+5fTmKV4ik92X6D+7ZZ1Zzqtguu+tNufK125
 HuQA=
X-Developer-Key: i=rshailu.yash@gmail.com; a=openpgp;
 fpr=9BD827261A7E6D357EBBABBEB67366E64DEF6269
X-Endpoint-Received: by B4 Relay for rshailu.yash@gmail.com/default with auth_id=2049
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Gigabyte's GSWApp SSDT (\GSA1) claims the SB800 SMBus registers, so
the driver does not bind and nothing on the bus is usable

  ACPI Warning: SystemIO range 0x0000000000000B00-0x0000000000000B08 conflicts with OpRegion 0x0000000000000B00-0x0000000000000B0F (\GSA1.SMBI)

The AML writes the main controller only while holding \GSA1.SME0, and
never changes the port select. On listed boards, bind anyway and hold
that mutex around each transfer.

Tested on a B850I AORUS PRO, BIOS FA9, kernel 7.3.11. Written with an
AI assistant (Claude Opus 5.5), reviewed and tested by me.

Signed-off-by: Yash Rachamalla <rshailu.yash@gmail.com>
---
 drivers/i2c/busses/i2c-piix4.c | 87 ++++++++++++++++++++++++++++++++++++++++--
 1 file changed, 84 insertions(+), 3 deletions(-)

diff --git a/drivers/i2c/busses/i2c-piix4.c b/drivers/i2c/busses/i2c-piix4.c
index a21e6d377b..8b3d34d26f 100644
--- a/drivers/i2c/busses/i2c-piix4.c
+++ b/drivers/i2c/busses/i2c-piix4.c
@@ -136,6 +136,59 @@ static const struct dmi_system_id piix4_dmi_ibm[] = {
 	{ }
 };
 
+/*
+ * Some Gigabyte firmware drives the main SB800 SMBus from AML (\GSA1 SSDT)
+ * and so claims its I/O range, guarding every AML transaction with a mutex.
+ * On boards verified to do so, bind anyway and hold that mutex per transfer.
+ */
+#define PIIX4_ACPI_MUTEX_TIMEOUT_MS	1000
+
+static const struct dmi_system_id piix4_dmi_acpi_mutex[] = {
+	{
+		.matches = {
+			DMI_MATCH(DMI_BOARD_VENDOR,
+				  "Gigabyte Technology Co., Ltd."),
+			DMI_MATCH(DMI_BOARD_NAME, "B850I AORUS PRO"),
+		},
+		.driver_data = "\\GSA1.SME0",
+	},
+	{ }
+};
+
+static acpi_handle piix4_acpi_mutex;
+
+static int piix4_acpi_mutex_init(struct device *dev, unsigned short smba)
+{
+	const struct dmi_system_id *id;
+	const char *mutex_path;
+	acpi_object_type type;
+	acpi_handle handle;
+	acpi_status status;
+
+	id = dmi_first_match(piix4_dmi_acpi_mutex);
+	if (!id)
+		return -ENODEV;
+	mutex_path = id->driver_data;
+
+	status = acpi_get_handle(NULL, (acpi_string)mutex_path, &handle);
+	if (ACPI_FAILURE(status)) {
+		dev_warn(dev, "Failed to get ACPI mutex %s: %s\n",
+			 mutex_path, acpi_format_exception(status));
+		return -ENODEV;
+	}
+
+	status = acpi_get_type(handle, &type);
+	if (ACPI_FAILURE(status) || type != ACPI_TYPE_MUTEX) {
+		dev_warn(dev, "ACPI object %s is not a mutex\n", mutex_path);
+		return -ENODEV;
+	}
+
+	piix4_acpi_mutex = handle;
+	dev_info(dev, "SMBus 0x%x shared with ACPI, serializing on %s\n",
+		 smba, mutex_path);
+	return 0;
+}
+
 /*
  * SB800 globals
  */
@@ -403,8 +456,14 @@ static int piix4_setup_sb800(struct pci_dev *PIIX4_dev,
 	if (retval)
 		return retval;
 
-	if (acpi_check_region(piix4_smba, SMBIOSIZE, piix4_driver.name))
-		return -ENODEV;
+	if (acpi_check_region(piix4_smba, SMBIOSIZE, piix4_driver.name)) {
+		if (aux)
+			return -ENODEV;
+
+		retval = piix4_acpi_mutex_init(&PIIX4_dev->dev, piix4_smba);
+		if (retval)
+			return retval;
+	}
 
 	if (!request_region(piix4_smba, SMBIOSIZE, piix4_driver.name)) {
 		dev_err(&PIIX4_dev->dev, "SMBus region 0x%x already in use!\n",
@@ -777,7 +836,7 @@ EXPORT_SYMBOL_NS_GPL(piix4_sb800_port_sel, "PIIX4_SMBUS");
  * Note: The selected port must be returned to the initial selection to avoid
  * problems on certain systems.
  */
-static s32 piix4_access_sb800(struct i2c_adapter *adap, u16 addr,
+static s32 __piix4_access_sb800(struct i2c_adapter *adap, u16 addr,
 		 unsigned short flags, char read_write,
 		 u8 command, int size, union i2c_smbus_data *data)
 {
@@ -863,6 +922,28 @@ static s32 piix4_access_sb800(struct i2c_adapter *adap, u16 addr,
 	return retval;
 }
 
+static s32 piix4_access_sb800(struct i2c_adapter *adap, u16 addr,
+			      unsigned short flags, char read_write,
+			      u8 command, int size, union i2c_smbus_data *data)
+{
+	s32 retval;
+
+	if (!piix4_acpi_mutex)
+		return __piix4_access_sb800(adap, addr, flags, read_write,
+					    command, size, data);
+
+	/* Also covers port selection: the AML expects the port it left */
+	if (ACPI_FAILURE(acpi_acquire_mutex(piix4_acpi_mutex, NULL,
+					    PIIX4_ACPI_MUTEX_TIMEOUT_MS)))
+		return -EBUSY;
+
+	retval = __piix4_access_sb800(adap, addr, flags, read_write,
+				      command, size, data);
+
+	acpi_release_mutex(piix4_acpi_mutex, NULL);
+	return retval;
+}
+
 static u32 piix4_func(struct i2c_adapter *adapter)
 {
 	return I2C_FUNC_SMBUS_QUICK | I2C_FUNC_SMBUS_BYTE |

---
base-commit: ec4bfec84a86f7dc056c3d44d7bf27e394e2c2d7
change-id: 20261229-master-fa16ce183b4d

Best regards,
--  
Yash Rachamalla <rshailu.yash@gmail.com>

