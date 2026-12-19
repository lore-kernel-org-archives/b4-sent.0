From: =?utf-8?q?Kutluk_Ka=C4=9Fan_T=C3=BCrkay?= <qaghan@proton.me>
Date: Sat, 19 Dec 2026 12:02:12 +0300
Subject: [PATCH] ALSA: hda/realtek: Add quirk for Acer Predator PHN16-73
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261219-phn16-73-alc245-v1-1-022905ef2be4@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMTQqDMBBA4avIrB1wYuPfVYqLGMc6RaIkVQTx7
 o26/BbvHRDYCwdokgM8bxJkdhGUJmBH4z6M0keDylRBimpcRkcFljmayaqXxkpnxEbb0lAPsVo
 8D7Lfx3f7OKzdl+3v2sB5/gGhWYNTcwAAAA==
X-Change-ID: 20261219-phn16-73-alc245-8501ea5c7a1d
To: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-kernel@vger.kernel.org, linux-sound@vger.kernel.org, 
 =?utf-8?q?Kutluk_Ka=C4=9Fan_T=C3=BCrkay?= <qaghan@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=1361; i=qaghan@proton.me;
 h=from:subject:message-id; bh=CvU6AZM1D7FPeliu4XF5ZvPaHSdu+b+l0uB5WAy++wU=;
 b=owGbwMvMwCWm+1L2RKR8znbG02pJDNlqHuoVYe9DFv74+dzcjs3eo+7KLNa1e2cJf186VVblY
 mn836bpHaUsDGJcDLJiiizWOZ9P9STN+tbNss8DZg4rE8gQBi5OAZhIQAIjw68l0eKzd9QZ7/95
 3va3weMTYl5+O444L26XWOjYdcLVcDUjw5bCh+waPBsEJr5XeDGXa9uevxGLuC13xSYUCDjPZ69
 g4QUA
X-Developer-Key: i=qaghan@proton.me; a=openpgp;
 fpr=3B6CF3CA8C629AF68B04BE482DE91DC8591F6CB7
X-Endpoint-Received: by B4 Relay for qaghan@proton.me/default with auth_id=1900
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a PCI quirk for the Acer Predator PHN16-73 (1025:1830) using
ALC245_FIXUP_ACER_MICMUTE_LED to enable the headset microphone and
mic-mute LED.

Signed-off-by: Kutluk Kağan Türkay <qaghan@proton.me>
---
 sound/hda/codecs/realtek/alc269.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/sound/hda/codecs/realtek/alc269.c b/sound/hda/codecs/realtek/alc269.c
index 4914343ea..cfef149eb 100644
--- a/sound/hda/codecs/realtek/alc269.c
+++ b/sound/hda/codecs/realtek/alc269.c
@@ -7849,6 +7849,7 @@ static const struct hda_quirk alc269_fixup_tbl[] = {
 	SND_PCI_QUIRK(0x1025, 0x1758, "Acer Nitro ANV15-41", ALC245_FIXUP_ACER_MICMUTE_LED),
 	SND_PCI_QUIRK(0x1025, 0x1826, "Acer Helios ZPC", ALC287_FIXUP_PREDATOR_SPK_CS35L41_I2C_2),
 	SND_PCI_QUIRK(0x1025, 0x182c, "Acer Helios ZPD", ALC287_FIXUP_PREDATOR_SPK_CS35L41_I2C_2),
+	SND_PCI_QUIRK(0x1025, 0x1830, "Acer Predator PHN16-73", ALC245_FIXUP_ACER_MICMUTE_LED),
 	SND_PCI_QUIRK(0x1025, 0x1844, "Acer Helios ZPS", ALC287_FIXUP_PREDATOR_SPK_CS35L41_I2C_2),
 	SND_PCI_QUIRK(0x1025, 0x1909, "Acer Nitro ANV16-42", ALC2XX_FIXUP_HEADSET_MIC),
 	SND_PCI_QUIRK(0x1028, 0x0470, "Dell M101z", ALC269_FIXUP_DELL_M101Z),

---
base-commit: e98de5351ed1f153c653cd434b09554201607764
change-id: 20261219-phn16-73-alc245-8501ea5c7a1d

Best regards,
--  
Kutluk Kağan Türkay <qaghan@proton.me>

