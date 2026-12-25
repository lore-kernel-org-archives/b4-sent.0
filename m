From: Zacrain <zacryon@proton.me>
Date: Fri, 25 Dec 2026 04:20:50 +0100
Subject: [PATCH] ALSA: hda/realtek: Enable headset mic on Acer Helios ZPD
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-acer-ph18-headset-mic-v1-1-ee66434c45f6@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQrCMBBG4auUWTvQBBqjVxEXcfJrRrCWTCtC6
 d2NuvwW761kqAqjY7dSxUtNn2OD23UkJY03sOZm8r0PzvuBk6DyVFzkgpQNMz9U2A0xH9CHGGR
 PrZ0qrvr+fU/nv2253CHzd0bb9gGwSLlOeQAAAA==
X-Change-ID: 20261225-acer-ph18-headset-mic-158d9e0686c7
To: Takashi Iwai <tiwai@suse.com>, Jaroslav Kysela <perex@perex.cz>
Cc: linux-sound@vger.kernel.org, 
 Stefan Binding <sbinding@opensource.cirrus.com>, 
 Zacrain <zacryon@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798168851; l=3225;
 i=zacryon@proton.me; s=20261225; h=from:subject:message-id;
 bh=phfeWSWx10lzUZPmDqcMarGDnC7pcUIMDSGEGTVsw/M=;
 b=wmoORHzKuUIJfzq/wfbGkCR2u/APnHpHEA+2ds/dzUNR3mtQ9QCreaVgbKhEg+1v/rzmXpDCk
 CzxWcEfAtVeBb/HJ2ijSkgf4y0kMPzbvqUKy0Nefd4Fj5kZkqu6kaVO
X-Developer-Key: i=zacryon@proton.me; a=ed25519;
 pk=SbPP//yvw495NXope/OmMV2QneJ55agumRSn28lRHa0=
X-Endpoint-Received: by B4 Relay for zacryon@proton.me/20261225 with auth_id=1993
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Acer Predator PH18-73 (Acer Helios ZPD, SSID 1025:182c)
uses an ALC245 codec and two CS35L41 amplifiers. The existing
speaker fixup does not enable the analog headset microphone.

The firmware marks pin 0x19 as unconnected (0x411111f0).

Chain alc2xx_fixup_headset_mic with the existing Predator
speaker fixup to enable headset microphone capture while
preserving the speaker and amplifier configuration.

Tested on physical hardware with multiple locally patched
CachyOS kernel releases over several months, including
7.4.0-3. Headset capture, jack detection, automatic device
switching and playback work.

Compile-tested alc269.o against the sound for-next tree using
Clang. No runtime test on that tree has been performed.

The fix was collaboratively developed by the submitter with
ChatGPT assistance. The submitter participated in code
development, review, kernel builds and hardware testing.
ChatGPT assisted with codec analysis, troubleshooting,
implementation and preparation of the commit message.

Fixes: d64cbb5ed922 ("ALSA: hda/realtek: Add support for Acer Helios Laptops using CS35L41 HDA")
Signed-off-by: Zacrain <zacryon@proton.me>
---
 sound/hda/codecs/realtek/alc269.c | 9 ++++++++-
 1 file changed, 8 insertions(+), 1 deletion(-)

diff --git a/sound/hda/codecs/realtek/alc269.c b/sound/hda/codecs/realtek/alc269.c
index 4914343ea..83b8f0afa 100644
--- a/sound/hda/codecs/realtek/alc269.c
+++ b/sound/hda/codecs/realtek/alc269.c
@@ -4759,6 +4759,7 @@ enum {
 	ALC294_FIXUP_ASUS_CS35L41_SPI_2,
 	ALC274_FIXUP_HP_AIO_BIND_DACS,
 	ALC287_FIXUP_PREDATOR_SPK_CS35L41_I2C_2,
+	ALC245_FIXUP_ACER_HELIOS_ZPD_HEADSET_MIC,
 	ALC285_FIXUP_ASUS_GA605K_HEADSET_MIC,
 	ALC269_FIXUP_POSITIVO_P15X_HEADSET_MIC,
 	ALC289_FIXUP_ASUS_ZEPHYRUS_DUAL_SPK,
@@ -6294,6 +6295,12 @@ static const struct hda_fixup alc269_fixups[] = {
 		.chained = true,
 		.chain_id = ALC255_FIXUP_PREDATOR_SUBWOOFER
 	},
+	[ALC245_FIXUP_ACER_HELIOS_ZPD_HEADSET_MIC] = {
+		.type = HDA_FIXUP_FUNC,
+		.v.func = alc2xx_fixup_headset_mic,
+		.chained = true,
+		.chain_id = ALC287_FIXUP_PREDATOR_SPK_CS35L41_I2C_2
+	},
 	[ALC256_FIXUP_MEDION_HEADSET_NO_PRESENCE] = {
 		.type = HDA_FIXUP_PINS,
 		.v.pins = (const struct hda_pintbl[]) {
@@ -7848,7 +7855,7 @@ static const struct hda_quirk alc269_fixup_tbl[] = {
 	SND_PCI_QUIRK(0x1025, 0x173b, "Acer Swift SFG16-72", ALC245_FIXUP_ACER_MICMUTE_LED),
 	SND_PCI_QUIRK(0x1025, 0x1758, "Acer Nitro ANV15-41", ALC245_FIXUP_ACER_MICMUTE_LED),
 	SND_PCI_QUIRK(0x1025, 0x1826, "Acer Helios ZPC", ALC287_FIXUP_PREDATOR_SPK_CS35L41_I2C_2),
-	SND_PCI_QUIRK(0x1025, 0x182c, "Acer Helios ZPD", ALC287_FIXUP_PREDATOR_SPK_CS35L41_I2C_2),
+	SND_PCI_QUIRK(0x1025, 0x182c, "Acer Helios ZPD", ALC245_FIXUP_ACER_HELIOS_ZPD_HEADSET_MIC),
 	SND_PCI_QUIRK(0x1025, 0x1844, "Acer Helios ZPS", ALC287_FIXUP_PREDATOR_SPK_CS35L41_I2C_2),
 	SND_PCI_QUIRK(0x1025, 0x1909, "Acer Nitro ANV16-42", ALC2XX_FIXUP_HEADSET_MIC),
 	SND_PCI_QUIRK(0x1028, 0x0470, "Dell M101z", ALC269_FIXUP_DELL_M101Z),

---
base-commit: e98de5351ed1f153c653cd434b09554201607764
change-id: 20261225-acer-ph18-headset-mic-158d9e0686c7

Best regards,
--  
Zacrain <zacryon@proton.me>

