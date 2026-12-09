From: Adam Banko <banko.adam@gmail.com>
Date: Wed, 09 Dec 2026 22:58:06 +0100
Subject: [PATCH] watchdog: sp5100_tco: Enable the timer on HP t630 Thin
 Client
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-sp5100-t630-quirk-v1-1-0b1c8c0ae13c@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yXMQQ5EQBBA0atIrVVS3R3CXEUs6CmUSTBdiETcX
 c9YvsX/JygHYYVXckLgXVTmKcKkCfihmXpGeUeDJZsbSyXqkhkiXHNH+N0kfNBnjTNMRUuuhNg
 tgTs5/s+qfqxbO7JffyO4rhu3A5yWdQAAAA==
X-Change-ID: 20261209-sp5100-t630-quirk-c5a31e08b039
To: Wim Van Sebroeck <wim@linux-watchdog.org>, 
 Guenter Roeck <linux@roeck-us.net>
Cc: linux-watchdog@vger.kernel.org, Adam Banko <banko.adam@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796853486; l=5195;
 i=banko.adam@gmail.com; s=20261209; h=from:subject:message-id;
 bh=8VeQqxq1CFDmqfmqtu69VQw1OthqbKmm/lj3NKdlnYM=;
 b=JcHMYAQpWWxXwvvYZmPKTIMSey9LF8vhVrBSzq6o0pLjDt+UiVpGfewoM5Fii8oSy0mDEUCDf
 kjMnQyPSBFSCoVMmK3ew8h/p6Fyrc3CeBXivm54/Gfr5Ks56WeVDpLh
X-Developer-Key: i=banko.adam@gmail.com; a=ed25519;
 pk=yJs7lICycfZgsiVNABHlhKCrBHYSd1LwBHE2a03G9G8=
X-Endpoint-Received: by B4 Relay for banko.adam@gmail.com/20261209 with auth_id=1817
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On the HP t630 Thin Client (AMD GX-420GI, family 15h model 60h, FCH
SMBus controller 1022:790b rev 0x4a, BIOS M40 v01.17), the firmware
leaves EFCH_PM_DECODEEN_WDT_TMREN (PMx00 bit 7) clear. The driver then
uses the ACPI MMIO alias at 0xfed80b00, finds the WatchdogDisable bit
set in the control register (WDTx00 = 0x00000008) and fails to probe
with "Watchdog hardware is disabled".

As on the newer FCH handled by the efch_mmio path, this bit does more
than enable decoding of EFCH_PM_WDT_ADDR: it also starts the timer.
Setting it on this system (PMx00 0x77 -> 0xf7) clears WatchdogDisable
(WDTx00 = 0x00000000), and the driver then probes and works. The
documented enable is not enough: WatchDogOptions (PMx00[27:26]) is
already 00b in the firmware state and the driver rewrites it, yet
WatchdogDisable stays set through a full probe; only bit 7 clears it.
The BKDG for family 15h models 60h-6fh (50742) documents the bit only as
the decode enable for 0xfeb00000.

Setting the bit does not make EFCH_PM_WDT_ADDR usable on this system.
The firmware assigns the register BAR of the integrated GPU (00:01.0,
Wani [1002:9874]) to the same address, and the GPU, not the watchdog,
answers there: with the bit set, reads of 0xfeb00000 and 0xfeb00004
return constant values while the watchdog counts down.

  Memory at feb00000 (32-bit, non-prefetchable) [size=256K]

Add a DMI quirk for this system. When it matches and the ACPI MMIO alias
is enabled (EFCH_PM_ISACONTROL_MMIOEN), set the bit if the firmware left
it clear, and use only the alias. Read ISACONTROL before DECODEEN so
that the alias address is known first. Other efch systems keep the
current behaviour.

Tested on an HP t630:

- Probe with the firmware state: "Enabling watchdog timer", then "Using
  0xfed80b00 for watchdog MMIO address", /dev/watchdog0 works.
- Unload and reload: the bit is already set, the reload uses the alias
  again.
- echo c > /proc/sysrq-trigger with kernel.panic=0: the system resets,
  bootstatus reports WDIOF_CARDRESET after the reboot.
- With the bit set, amdgpu binds (register mmio base 0xFEB00000) and
  initializes without errors, the watchdog keeps running, and the crash
  test above still resets the system.

Link: https://lore.kernel.org/linux-watchdog/CADzV645QcOFzH7Nub9aSatxkM7No5vxf5r40EWGP4F+OpGqyPw@mail.gmail.com/
Signed-off-by: Adam Banko <banko.adam@gmail.com>
---
This patch was developed with help from Claude Opus 5.5 and Fable 5.2
(Anthropic): they did the analysis, drafted the code and this message,
and ran the tests on my t630; I reviewed every line. The driver was
built and tested as an out-of-tree module against 6.18.66, with a
one-line compatibility shim for devm_kzalloc_obj(); the tested source is
identical to this patch. It also builds cleanly in the watchdog-next
tree with W=1.
---
 drivers/watchdog/sp5100_tco.c | 36 ++++++++++++++++++++++++++++++++----
 1 file changed, 32 insertions(+), 4 deletions(-)

diff --git a/drivers/watchdog/sp5100_tco.c b/drivers/watchdog/sp5100_tco.c
index 96ff3c5d1..88f38a3e4 100644
--- a/drivers/watchdog/sp5100_tco.c
+++ b/drivers/watchdog/sp5100_tco.c
@@ -271,6 +271,24 @@ static bool sp5100_tco_allow_unreserved_mmio(struct sp5100_tco *tco,
 	       dmi_check_system(sp5100_tco_unreserved_mmio_dmi);
 }
 
+/*
+ * The HP t630 Thin Client firmware leaves EFCH_PM_DECODEEN_WDT_TMREN clear,
+ * so the watchdog reports itself disabled. As on later EFCH versions, this
+ * bit both enables decoding of EFCH_PM_WDT_ADDR and starts the timer.
+ * The firmware also places the integrated GPU's register BAR at
+ * EFCH_PM_WDT_ADDR, so on this system set the bit, but access the
+ * watchdog only through its ACPI MMIO alias.
+ */
+static const struct dmi_system_id sp5100_tco_efch_alias_only_dmi[] = {
+	{
+		.matches = {
+			DMI_MATCH(DMI_SYS_VENDOR, "HP"),
+			DMI_MATCH(DMI_PRODUCT_NAME, "HP t630 Thin Client"),
+		},
+	},
+	{}
+};
+
 static u32 sp5100_tco_request_region(struct device *dev,
 				     u32 mmio_addr,
 				     const char *dev_name)
@@ -527,14 +545,24 @@ static int sp5100_tco_setupdevice(struct device *dev,
 		break;
 	case efch:
 		dev_name = SB800_DEVNAME;
-		val = sp5100_tco_read_pm_reg8(EFCH_PM_DECODEEN);
-		if (val & EFCH_PM_DECODEEN_WDT_TMREN)
-			mmio_addr = EFCH_PM_WDT_ADDR;
-
 		val = sp5100_tco_read_pm_reg8(EFCH_PM_ISACONTROL);
 		if (val & EFCH_PM_ISACONTROL_MMIOEN)
 			alt_mmio_addr = EFCH_PM_ACPI_MMIO_ADDR +
 				EFCH_PM_ACPI_MMIO_WDT_OFFSET;
+
+		val = sp5100_tco_read_pm_reg8(EFCH_PM_DECODEEN);
+		if (dmi_check_system(sp5100_tco_efch_alias_only_dmi)) {
+			if (alt_mmio_addr &&
+			    !(val & EFCH_PM_DECODEEN_WDT_TMREN)) {
+				dev_info(dev, "Enabling watchdog timer\n");
+				sp5100_tco_update_pm_reg8(EFCH_PM_DECODEEN, 0xff,
+							  EFCH_PM_DECODEEN_WDT_TMREN);
+			}
+			break;
+		}
+
+		if (val & EFCH_PM_DECODEEN_WDT_TMREN)
+			mmio_addr = EFCH_PM_WDT_ADDR;
 		break;
 	default:
 		return -ENODEV;

---
base-commit: f6e631428189341348f5607f640675ad37245a63
change-id: 20261209-sp5100-t630-quirk-c5a31e08b039

Best regards,
--  
Adam Banko <banko.adam@gmail.com>

