From: Andreas Paul <a.paul@paro-it.de>
Date: Wed, 09 Dec 2026 21:10:55 +0100
Subject: [PATCH 1/2] ASoC: amd: acp: Add ACP70 ACPI flag override for ASUS
 Zenbook 14 UM3406GA
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-um3406ga-mic-v1-1-97c74a00ea5a@paro-it.de>
References: <20261209-um3406ga-mic-v1-0-97c74a00ea5a@paro-it.de>
In-Reply-To: <20261209-um3406ga-mic-v1-0-97c74a00ea5a@paro-it.de>
To: Vijendar Mukunda <Vijendar.Mukunda@amd.com>, 
 Venkata Prasad Potturu <venkataprasad.potturu@amd.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, stable@vger.kernel.org, 
 Andreas Paul <a.paul@paro-it.de>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796847147; l=1551;
 i=a.paul@paro-it.de; s=20261209; h=from:subject:message-id;
 bh=ZSSZEHD6sebWs3MFMMpgaIPN+s6/cgvXFBvMdp7fTxk=;
 b=nnd/7RdK8DQ/zgtSsnkbHyqxzA/k4oiPR8atxNAEfy0UuA45s2GfRNudBSeAkWiHMyGlHymui
 Q87939wXyaTA7AWpBUgj0B/xJ2zJAUBPTzacl+RpL9XsArNdsrCU7GC
X-Developer-Key: i=a.paul@paro-it.de; a=ed25519;
 pk=KG07upv+LR2MEemqgVSnOGPWu0JR7Myy8ga0suQL5UA=
X-Endpoint-Received: by B4 Relay for a.paul@paro-it.de/20261209 with auth_id=1815
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The ASUS Zenbook 14 UM3406GA (ACP PCI revision 0x72) sets
acp-audio-config-flag to 0x10 (FLAG_AMD_LEGACY_ONLY_DMIC) and returns 0
from _WOV, although its PDM microphone is described in ACPI
(acp-audio-device-type is PDM). snd_acp_pci binds the ACP without a
DMIC, the kernel logs "No matching ASoC machine driver found" and the
internal microphone is missing.

Add the model to acp70_acpi_flag_override_table, as already done for
the Zenbook S14 UM5406GA and S16 UM5606GA, so that snd_pci_ps handles
the ACP and registers the DMIC.

Tested on the UM3406GA (BIOS 305) with a 7.3.6 kernel: the DMIC
capture device appears and the internal microphone records.

The root cause analysis and this changelog were drafted with the help of
an AI coding assistant (Claude Code); the change was reviewed and tested
by me on the device.

Cc: stable@vger.kernel.org
Signed-off-by: Andreas Paul <a.paul@paro-it.de>
---
 sound/soc/amd/acp-config.c | 7 +++++++
 1 file changed, 7 insertions(+)

diff --git a/sound/soc/amd/acp-config.c b/sound/soc/amd/acp-config.c
index d98b0c16a..00d6d1531 100644
--- a/sound/soc/amd/acp-config.c
+++ b/sound/soc/amd/acp-config.c
@@ -188,6 +188,13 @@ static const struct dmi_system_id acp70_acpi_flag_override_table[] = {
 			DMI_MATCH(DMI_PRODUCT_NAME, "16U55U"),
 		},
 	},
+	{
+		/* ASUS Zenbook 14 UM3406GA (ACP 7.2) */
+		.matches = {
+			DMI_MATCH(DMI_BOARD_VENDOR, "ASUSTeK COMPUTER INC."),
+			DMI_MATCH(DMI_PRODUCT_NAME, "Zenbook 14 UM3406GA"),
+		},
+	},
 	{}
 };
 

-- 
2.47.3

