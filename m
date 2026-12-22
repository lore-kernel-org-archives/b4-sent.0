From: Mayank Raut <msingh2127@gmail.com>
Date: Tue, 22 Dec 2026 09:29:44 +0000
Subject: [PATCH 2/2] Bluetooth: btrtl: Add support for RTL8822E with UART
 interface
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-rtl8822es-bt-v1-2-106cae069e73@gmail.com>
References: <20261222-rtl8822es-bt-v1-0-106cae069e73@gmail.com>
In-Reply-To: <20261222-rtl8822es-bt-v1-0-106cae069e73@gmail.com>
To: Marcel Holtmann <marcel@holtmann.org>, 
 Luiz Augusto von Dentz <luiz.dentz@gmail.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Vasily Khoruzhick <anarsoul@gmail.com>, 
 Alistair Francis <alistair@alistair23.me>, Max Chou <max.chou@realtek.com>, 
 Hilda Wu <hildawu@realtek.com>, linux-bluetooth@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797931788; l=2855;
 i=msingh2127@gmail.com; s=20261216; h=from:subject:message-id;
 bh=sKpYg639IrcPVfFudIu/WDU10g6B725lUKnas7XmdLs=;
 b=XQ9ivqRmQ+5hO/rGMLD4iICepD0NnYr3yNDFpJuezPdSrz0F32kZ0s+CnrdmibZOGkDxWbgqD
 9mNq7c+P1sjCJPByBdUollxNdZWHQoXFWUsQfBstJs8d2oGd0hky1Ba
X-Developer-Key: i=msingh2127@gmail.com; a=ed25519;
 pk=ovdfAebwOSneWpC4XMCc7d3WfD6+yQ/WxX4HXjHzoWc=
X-Endpoint-Received: by B4 Relay for msingh2127@gmail.com/20261216 with auth_id=1898
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Bluetooth function of the RTL8822ES (SDIO Wi-Fi with UART
Bluetooth) reports lmp_subver 0x8822 and hci_rev 0x000e. Its firmware
patch has project ID 33.

btrtl already detects the 8822E through the vendor register read, but
the IC table has no UART entry for it. It then sends the drop firmware
command (0xfc66), which resets the controller and the H5 link. The
next register read times out and setup starts over, in a loop.

Add a UART 8822E entry with ROM version, configuration file and the
MSFT extension, as for the 8822C, recognise project ID 33 in the
firmware, and enable wideband speech for it.

Signed-off-by: Mayank Raut <msingh2127@gmail.com>
---
 drivers/bluetooth/btrtl.c | 14 ++++++++++++++
 1 file changed, 14 insertions(+)

diff --git a/drivers/bluetooth/btrtl.c b/drivers/bluetooth/btrtl.c
index 35a2c9d3380c..c3f1e8b1fc78 100644
--- a/drivers/bluetooth/btrtl.c
+++ b/drivers/bluetooth/btrtl.c
@@ -69,6 +69,7 @@ enum btrtl_chip_id {
 	CHIP_ID_8852A = 18,
 	CHIP_ID_8852B = 20,
 	CHIP_ID_8852C = 25,
+	CHIP_ID_8822E = 33,
 	CHIP_ID_8851B = 36,
 	CHIP_ID_8922A = 44,
 	CHIP_ID_8852BT = 47,
@@ -257,6 +258,15 @@ static const struct id_table ic_id_table[] = {
 	  .cfg_name = "rtl_bt/rtl8822cs_config",
 	  .hw_info  = "rtl8822cs" },
 
+	/* 8822E with UART interface */
+	{ IC_INFO(RTL_ROM_LMP_8822B, 0xe, 0xc, HCI_UART),
+	  .config_needed = true,
+	  .has_rom_version = true,
+	  .has_msft_ext = true,
+	  .fw_name  = "rtl_bt/rtl8822es_fw",
+	  .cfg_name = "rtl_bt/rtl8822es_config",
+	  .hw_info  = "rtl8822es" },
+
 	/* 8822C with USB interface */
 	{ IC_INFO(RTL_ROM_LMP_8822B, 0xc, 0xa, HCI_USB),
 	  .config_needed = false,
@@ -668,6 +678,7 @@ static int rtlbt_parse_firmware(struct hci_dev *hdev,
 		{ RTL_ROM_LMP_8852A, 18 },	/* 8852A */
 		{ RTL_ROM_LMP_8852A, 20 },	/* 8852B */
 		{ RTL_ROM_LMP_8852A, 25 },	/* 8852C */
+		{ RTL_ROM_LMP_8822B, 33 },	/* 8822E */
 		{ RTL_ROM_LMP_8851B, 36 },	/* 8851B */
 		{ RTL_ROM_LMP_8922A, 44 },	/* 8922A */
 		{ RTL_ROM_LMP_8852A, 47 },	/* 8852BT */
@@ -1311,6 +1322,7 @@ void btrtl_set_quirks(struct hci_dev *hdev, struct btrtl_device_info *btrtl_dev)
 	/* Enable WBS supported for the specific Realtek devices. */
 	switch (btrtl_dev->project_id) {
 	case CHIP_ID_8822C:
+	case CHIP_ID_8822E:
 	case CHIP_ID_8852A:
 	case CHIP_ID_8852B:
 	case CHIP_ID_8852C:
@@ -1549,6 +1561,8 @@ MODULE_FIRMWARE("rtl_bt/rtl8822b_fw.bin");
 MODULE_FIRMWARE("rtl_bt/rtl8822b_config.bin");
 MODULE_FIRMWARE("rtl_bt/rtl8822cs_fw.bin");
 MODULE_FIRMWARE("rtl_bt/rtl8822cs_config.bin");
+MODULE_FIRMWARE("rtl_bt/rtl8822es_fw.bin");
+MODULE_FIRMWARE("rtl_bt/rtl8822es_config.bin");
 MODULE_FIRMWARE("rtl_bt/rtl8822cu_fw.bin");
 MODULE_FIRMWARE("rtl_bt/rtl8822cu_config.bin");
 MODULE_FIRMWARE("rtl_bt/rtl8851bu_fw.bin");

-- 
2.43.0

