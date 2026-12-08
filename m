From: Ivan Novikov <ivan@novikov.lv>
Date: Tue, 08 Dec 2026 11:12:14 +0800
Subject: [PATCH v2] ALSA: hda/realtek: Fix headset mic and buttons on Acer
 Predator PT315-53
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-acer-pt315-headset-v2-1-cddb357826b0@novikov.lv>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32Nyw6CMBBFf4XM2jFMefhY+R+GRaFTGTWUtLXRE
 P5dwL3Lk5x77gSBvXCAczaB5yRB3LCA2mXQ9Xq4MYpZGFSualJ5ibpjj2MsqMKetQkcsThoo0p
 q8yNbWIajZyvvLXptfhxe7Z27uJZWo5cQnf9sr4lW7+9BIiQ0XJ+IS22trS6DS/Jwaf9M0Mzz/
 AUcUhXuxwAAAA==
X-Change-ID: 20261204-acer-pt315-headset-37ad241b08ef
To: Takashi Iwai <tiwai@suse.com>
Cc: Jaroslav Kysela <perex@perex.cz>, linux-sound@vger.kernel.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Ivan Novikov <ivan@novikov.lv>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796699540; l=4255;
 i=ivan@novikov.lv; s=20261204; h=from:subject:message-id;
 bh=3Bs6i+wAHj8bWwPA1BYZ02iMFEWAys/UGcwwrEOlTpM=;
 b=wDw5jX8U39Sl85r0nynUc79zR4bYdo8mhpeNP/zDSlA7i0AmstpC+Hw48bTwxZ+5VZuxrH/jI
 98uB4HvQ5d7Dh4+rxV4Jd8w2Uarl8/+utSyg3QeMmlzt+92FI2UXNyF
X-Developer-Key: i=ivan@novikov.lv; a=ed25519;
 pk=Y1y7agMchVPTrOAvICkeJDz34HtdGN9UwuXEtfef3Ig=
X-Endpoint-Received: by B4 Relay for ivan@novikov.lv/20261204 with auth_id=1738
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The BIOS of the Acer Predator PT315-53 (ALC295, SSID 1025:1540) leaves
the combo jack mic pin 0x19 unconfigured, so a headset mic does not
work.

The pin's presence detect works only after the jack has been switched
to headset mode, and the driver does that only while the headset mic
is the selected input, so auto-mic never picks it.  Configure 0x19 as
a headset mic without presence detect, disable auto-mic so the input
is selected manually, and enable the headset button detection.

Tested with a 4-pole CTIA headset: the mic and the volume keys work,
and the internal mic still works when selected.

The analysis, the fixup and this changelog were produced with the AI
coding assistant Claude (Opus 5.5) in an interactive session; I
reviewed the result and tested it on the affected machine.

Cc: stable@vger.kernel.org
Signed-off-by: Ivan Novikov <ivan@novikov.lv>
---
ALC2XX_FIXUP_HEADSET_MIC, used for several Acer Nitro models with the
same codec, is not enough on this machine: it configures the pin but
never switches the combo jack into headset mode, so the mic records
only noise.  The new fixup follows alc287_fixup_legion_16iax10h_aw88399(),
which combines alc_fixup_headset_mode_no_hp_mic(), alc_fixup_headset_jack()
and suppress_auto_mic in the same way.
---
Changes in v2:
- Shorten the code comment and the changelog
- Drop the new model string
- Disclose the use of an AI coding assistant in the changelog
- Link to v1: https://patch.msgid.link/20261204-acer-pt315-headset-v1-1-de691e4afff5@novikov.lv
---
 sound/hda/codecs/realtek/alc269.c | 24 ++++++++++++++++++++++++
 1 file changed, 24 insertions(+)

diff --git a/sound/hda/codecs/realtek/alc269.c b/sound/hda/codecs/realtek/alc269.c
index a4b433387..07b8b7091 100644
--- a/sound/hda/codecs/realtek/alc269.c
+++ b/sound/hda/codecs/realtek/alc269.c
@@ -3993,6 +3993,24 @@ static void alc2xx_fixup_headset_mic(struct hda_codec *codec,
 	}
 }
 
+/* Headset mic presence is detectable only in headset mode; select it manually */
+static void alc295_fixup_acer_headset_jack(struct hda_codec *codec,
+					   const struct hda_fixup *fix, int action)
+{
+	struct alc_spec *spec = codec->spec;
+	static const struct hda_pintbl pincfgs[] = {
+		{ 0x19, 0x03a1113c }, /* headset mic, no presence detect */
+		{ }
+	};
+
+	if (action == HDA_FIXUP_ACT_PRE_PROBE) {
+		snd_hda_apply_pincfgs(codec, pincfgs);
+		spec->gen.suppress_auto_mic = 1;
+	}
+	alc_fixup_headset_mode_no_hp_mic(codec, fix, action);
+	alc_fixup_headset_jack(codec, fix, action);
+}
+
 static void alc245_fixup_hp_spectre_x360_eu0xxx(struct hda_codec *codec,
 					  const struct hda_fixup *fix, int action)
 {
@@ -4608,6 +4626,7 @@ enum {
 	ALC287_FIXUP_CS35L41_I2C_4_THINKPAD_ACPI,
 	ALC287_FIXUP_MG_RTKC_CSAMP_CS35L41_I2C_4_THINKPAD,
 	ALC2XX_FIXUP_HEADSET_MIC,
+	ALC295_FIXUP_ACER_HEADSET_JACK,
 	ALC289_FIXUP_DELL_CS35L41_SPI_2,
 	ALC256_FIXUP_ACER_SFG16_MICMUTE_LED,
 	ALC256_FIXUP_ACER_HEADSET_MICMUTE_LED,
@@ -7288,6 +7307,10 @@ static const struct hda_fixup alc269_fixups[] = {
 		.type = HDA_FIXUP_FUNC,
 		.v.func = alc2xx_fixup_headset_mic,
 	},
+	[ALC295_FIXUP_ACER_HEADSET_JACK] = {
+		.type = HDA_FIXUP_FUNC,
+		.v.func = alc295_fixup_acer_headset_jack,
+	},
 	[ALC289_FIXUP_DELL_CS35L41_SPI_2] = {
 		.type = HDA_FIXUP_FUNC,
 		.v.func = cs35l41_fixup_spi_two,
@@ -7661,6 +7684,7 @@ static const struct hda_quirk alc269_fixup_tbl[] = {
 	SND_PCI_QUIRK(0x1025, 0x151e, "Acer Nitro AN515-45", ALC2XX_FIXUP_HEADSET_MIC),
 	SND_PCI_QUIRK(0x1025, 0x1534, "Acer Predator PH315-54", ALC255_FIXUP_ACER_MIC_NO_PRESENCE),
 	SND_PCI_QUIRK(0x1025, 0x1539, "Acer Nitro 5 AN515-57", ALC2XX_FIXUP_HEADSET_MIC),
+	SND_PCI_QUIRK(0x1025, 0x1540, "Acer Predator PT315-53", ALC295_FIXUP_ACER_HEADSET_JACK),
 	SND_PCI_QUIRK(0x1025, 0x159c, "Acer Nitro 5 AN515-58", ALC287_FIXUP_ACER_MICMUTE_LED),
 	SND_PCI_QUIRK(0x1025, 0x1597, "Acer Nitro 5 AN517-55", ALC2XX_FIXUP_HEADSET_MIC),
 	SND_PCI_QUIRK(0x1025, 0x159e, "Acer Nitro 5 AN515-46", ALC2XX_FIXUP_HEADSET_MIC),

---
base-commit: 9cef9067672e1bdd71b397264d03515ffed099f7
change-id: 20261204-acer-pt315-headset-37ad241b08ef

Best regards,
--  
Ivan Novikov <ivan@novikov.lv>

