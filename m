From: exioz <l1ax@pm.me>
Date: Wed, 30 Dec 2026 11:49:06 +0500
Subject: [PATCH] usb: typec: ucsi: acpi: Add quirk for ASUS Zenbook S 16
 UM5606WA
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-ucsi-um5606wa-quirk-v1-1-e7c076e38e94@pm.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3Myw5AMBBA0V+RWZukBq34FbHwGEzEq02RiH/XW
 J7FvQ84tsIOyugBy6c42daAJI6gm5p1ZJQ+GEiRTihV6Dsn6JdcK301eHixMypj2BClbZEVEMr
 d8iD3f63q9/0A4k98EmUAAAA=
X-Change-ID: 20261230-ucsi-um5606wa-quirk-077e7223b848
To: heikki.krogerus@linux.intel.com, gregkh@linuxfoundation.org
Cc: linux-usb@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, exioz <l1ax@pm.me>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798613387; l=4449;
 i=l1ax@pm.me; s=20261230; h=from:subject:message-id;
 bh=ABF/baZ0DtVmwY63wkZHY8AB9/kj1QorLzK8bfozx/U=;
 b=uCkMsoV0iSlBtF1rKmM+VGEAq0iCgLjBBu9WX5AHk/pF0mG2PtzQKLFbBp7eBTCHUWO+Cxu9i
 +XuceUp9JvYA33lXJq30OkLVcEcEWyHP/vyFZfs3cw1UpY0aYJPPZRB
X-Developer-Key: i=l1ax@pm.me; a=ed25519;
 pk=say+rTluW9gIBC2haHMbzbgGbmkDcJvwFCrybBsQJT0=
X-Endpoint-Received: by B4 Relay for l1ax@pm.me/20261230 with auth_id=2053
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The UCSI 1.1 PPM on the ASUS Zenbook S 16 UM5606WA (BIOS UM5606WA.321)
has three firmware bugs that hide all USB PD power information:

- GET_CAPABILITY reports no optional features, so the driver never
  issues GET_PDOS, although the PPM supports it. No PDOs are registered
  and the port power supply reports 0 V / 0 A.
- GET_CAPABILITY reports bcdPDVersion 0x0030 instead of 0x0300, shown
  as PD revision 0.3 in sysfs.
- GET_PDOS always sets the CCI data length to 16. For port Source/Sink
  and partner Sink Capabilities, MESSAGE_IN[0] holds the byte count of
  the PDOs, which follow from byte 1. Partner Source Capabilities start
  at byte 0, without the count.

For example, port Sink Capabilities read as 08 2c 91 01 3e 45 41 06
(5 V / 3 A, 20 V / 3.25 A), while the Source Capabilities of a USB-C
monitor that supplies 60 W read as 2c 91 11 3f 2c d1 02 00 2c b1 04 00
2c 41 06 00 (5/9/15/20 V at 3 A).

Add a sync_control wrapper for this board that sets
UCSI_CAP_PDO_DETAILS, fixes the PD revision, and returns GET_PDOS data
without the count byte, with a matching CCI data length.

Cc: stable@vger.kernel.org
Signed-off-by: exioz <l1ax@pm.me>
---
Tested on v6.18.68 (UM5606WA, BIOS 321) with the same change;
mainline build-tested only.
---
 drivers/usb/typec/ucsi/ucsi_acpi.c | 70 ++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++
 1 file changed, 70 insertions(+)

diff --git a/drivers/usb/typec/ucsi/ucsi_acpi.c b/drivers/usb/typec/ucsi/ucsi_acpi.c
index e685b65..547d2f3 100644
--- a/drivers/usb/typec/ucsi/ucsi_acpi.c
+++ b/drivers/usb/typec/ucsi/ucsi_acpi.c
@@ -249,6 +249,69 @@ static const struct ucsi_operations ucsi_dell_ops = {
 	.async_control = ucsi_acpi_async_control
 };
 
+/*
+ * ASUS Zenbook S 16 UM5606WA (UCSI 1.1): GET_CAPABILITY reports no optional
+ * features and PD revision 0x0030, but GET_PDOS works. CCI always reports 16
+ * bytes of data. MESSAGE_IN starts with the byte count of the PDOs that follow,
+ * except for partner Source Capabilities, which start at byte 0.
+ */
+static int ucsi_zenbook_s16_sync_control(struct ucsi *ucsi, u64 command,
+					 u32 *cci, void *val, size_t len,
+					 void *msg_out, size_t msg_out_size)
+{
+	struct ucsi_capability *cap = val;
+	u8 buf[16];
+	u8 *pdos = buf;
+	size_t n;
+	int ret;
+
+	if (UCSI_COMMAND(command) != UCSI_GET_PDOS) {
+		ret = ucsi_sync_control_common(ucsi, command, cci, val, len,
+					       msg_out, msg_out_size);
+		if (!ret && val && UCSI_COMMAND(command) == UCSI_GET_CAPABILITY &&
+		    (*cci & UCSI_CCI_COMMAND_COMPLETE)) {
+			cap->features |= UCSI_CAP_PDO_DETAILS;
+			if (cap->pd_version == 0x0030)
+				cap->pd_version = 0x0300;
+		}
+		return ret;
+	}
+
+	ret = ucsi_sync_control_common(ucsi, command, cci, NULL, 0, NULL, 0);
+	if (ret || !val || (*cci & UCSI_CCI_ERROR) ||
+	    !(*cci & UCSI_CCI_COMMAND_COMPLETE))
+		return ret;
+
+	ret = ucsi_acpi_read_message_in(ucsi, buf, sizeof(buf));
+	if (ret)
+		return ret;
+
+	if ((command & UCSI_GET_PDOS_PARTNER_PDO(1)) &&
+	    (command & UCSI_GET_PDOS_SRC_PDOS)) {
+		for (n = 0; n + 4 <= len && get_unaligned_le32(buf + n); n += 4)
+			;
+	} else {
+		pdos = buf + 1;
+		n = round_down(min3((size_t)buf[0], sizeof(buf) - 1, len), 4);
+	}
+
+	memcpy(val, pdos, n);
+	memset((u8 *)val + n, 0, len - n);
+	*cci = (*cci & ~GENMASK(15, 8)) | ((u32)n << 8);
+
+	return 0;
+}
+
+static const struct ucsi_operations ucsi_zenbook_s16_ops = {
+	.read_version = ucsi_acpi_read_version,
+	.read_cci = ucsi_acpi_read_cci,
+	.poll_cci = ucsi_acpi_poll_cci,
+	.read_message_in = ucsi_acpi_read_message_in,
+	.write_message_out = ucsi_acpi_write_message_out,
+	.sync_control = ucsi_zenbook_s16_sync_control,
+	.async_control = ucsi_acpi_async_control
+};
+
 static const struct dmi_system_id ucsi_acpi_quirks[] = {
 	{
 		.matches = {
@@ -264,6 +327,13 @@ static const struct dmi_system_id ucsi_acpi_quirks[] = {
 		},
 		.driver_data = (void *)&ucsi_acer_ops,
 	},
+	{
+		.matches = {
+			DMI_MATCH(DMI_SYS_VENDOR, "ASUSTeK COMPUTER INC."),
+			DMI_MATCH(DMI_BOARD_NAME, "UM5606WA"),
+		},
+		.driver_data = (void *)&ucsi_zenbook_s16_ops,
+	},
 	{
 		.matches = {
 			DMI_MATCH(DMI_SYS_VENDOR, "HP"),

---
base-commit: f69035c81d74357401522b7e4275fa6d7f482a85
change-id: 20261230-ucsi-um5606wa-quirk-077e7223b848

Best regards,
-- 
exioz <l1ax@pm.me>

