From: Andreas Paul <a.paul@paro-it.de>
Date: Wed, 09 Dec 2026 21:10:56 +0100
Subject: [PATCH 2/2] ASoC: amd: ps: Ignore _WOV on ASUS Zenbook 14 UM3406GA
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-um3406ga-mic-v1-2-97c74a00ea5a@paro-it.de>
References: <20261209-um3406ga-mic-v1-0-97c74a00ea5a@paro-it.de>
In-Reply-To: <20261209-um3406ga-mic-v1-0-97c74a00ea5a@paro-it.de>
To: Vijendar Mukunda <Vijendar.Mukunda@amd.com>, 
 Venkata Prasad Potturu <venkataprasad.potturu@amd.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, stable@vger.kernel.org, 
 Andreas Paul <a.paul@paro-it.de>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796847147; l=2825;
 i=a.paul@paro-it.de; s=20261209; h=from:subject:message-id;
 bh=Imm91Kj6dne6PZz8RjvJhQLHdyaB7AeAnx9nwQSiAfQ=;
 b=tmrcyzNGoUWhvgCO9bsUmTdO6si21fgKX+ZyTDgvS2HpnNSbcT4KY/ukAVOmtAxBHwtGeUseq
 nuk+irlDE+fACXR2OJzOiQlpdbKZMVQ95hluOi87oxcsNpHCn9Q6Fdf
X-Developer-Key: i=a.paul@paro-it.de; a=ed25519;
 pk=KG07upv+LR2MEemqgVSnOGPWu0JR7Myy8ga0suQL5UA=
X-Endpoint-Received: by B4 Relay for a.paul@paro-it.de/20261209 with auth_id=1815
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

get_acp63_device_config() only creates the PDM device when the ACPI
PDM controller has acp-audio-device-type PDM and _WOV does not return
0. The BIOS of the ASUS Zenbook 14 UM3406GA (version 305) describes
the PDM controller correctly, but _WOV returns a constant 0:

    Name (WOVS, 0x00)
    Method (_WOV, 0, NotSerialized) { Return (WOVS) }

WOVS is not written anywhere else in the ACPI tables, so the internal
microphone is never registered. snd_pci_ps probes, skips the platform
device creation and no capture device for the DMIC appears.

Add a DMI table of models on which _WOV is ignored, and list the
UM3406GA there. Together with the entry in
acp70_acpi_flag_override_table this makes snd_pci_ps register the
PDM DMA device, the DMIC codec and the machine driver.

Tested on the UM3406GA (BIOS 305) with a 7.3.6 kernel: the DMIC
capture device appears and the internal microphone records.

The root cause analysis and this changelog were drafted with the help of
an AI coding assistant (Claude Code); the change was reviewed and tested
by me on the device.

Cc: stable@vger.kernel.org
Signed-off-by: Andreas Paul <a.paul@paro-it.de>
---
 sound/soc/amd/ps/pci-ps.c | 24 +++++++++++++++++++++---
 1 file changed, 21 insertions(+), 3 deletions(-)

diff --git a/sound/soc/amd/ps/pci-ps.c b/sound/soc/amd/ps/pci-ps.c
index 7490bf253..48cc006f6 100644
--- a/sound/soc/amd/ps/pci-ps.c
+++ b/sound/soc/amd/ps/pci-ps.c
@@ -10,6 +10,7 @@
 #include <linux/module.h>
 #include <linux/io.h>
 #include <linux/delay.h>
+#include <linux/dmi.h>
 #include <linux/platform_device.h>
 #include <linux/acpi.h>
 #include <linux/interrupt.h>
@@ -409,6 +410,21 @@ static int acp63_machine_register(struct device *dev)
 	return 0;
 }
 
+/*
+ * Models whose BIOS returns 0 from _WOV although the PDM microphone is
+ * present and described in ACPI. _WOV is ignored on these.
+ */
+static const struct dmi_system_id acp63_ignore_wov_table[] = {
+	{
+		/* ASUS Zenbook 14 UM3406GA (ACP 7.2) */
+		.matches = {
+			DMI_MATCH(DMI_BOARD_VENDOR, "ASUSTeK COMPUTER INC."),
+			DMI_MATCH(DMI_PRODUCT_NAME, "Zenbook 14 UM3406GA"),
+		},
+	},
+	{}
+};
+
 static int get_acp63_device_config(struct pci_dev *pci, struct acp63_dev_data *acp_data)
 {
 	struct acpi_device *pdm_dev;
@@ -437,9 +453,11 @@ static int get_acp63_device_config(struct pci_dev *pci, struct acp63_dev_data *a
 		}
 
 		handle = ACPI_HANDLE(&pci->dev);
-		ret = acpi_evaluate_integer(handle, "_WOV", NULL, &dmic_status);
-		if (!ACPI_FAILURE(ret))
-			wov_en = dmic_status;
+		if (!dmi_check_system(acp63_ignore_wov_table)) {
+			ret = acpi_evaluate_integer(handle, "_WOV", NULL, &dmic_status);
+			if (!ACPI_FAILURE(ret))
+				wov_en = dmic_status;
+		}
 	}
 
 	if (dmic_en && wov_en)

-- 
2.47.3

