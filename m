From: mostan <ping.mostan@gmail.com>
Date: Tue, 08 Dec 2026 21:12:30 +0300
Subject: [PATCH] ALSA: hda/realtek: Add quirk for HP EliteBook x360 1040 G7
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-alc269-hp-1040g7-v1-1-8c74c7f61b9c@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDMBBA0avIrDuQCZLUXkW60DhJphSVREtBv
 LtRl2/x/waZk3CGV7VB4p9kmcYCelTgYjcGRhmKQSttSKsndl+nTYNxRlK1ChaN9bX1ZJgagpL
 Nib38r2X7vp3X/sNuOT+w7weJvPUedAAAAA==
X-Change-ID: 20261208-alc269-hp-1040g7-67f47f16e191
To: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, linux-kernel@vger.kernel.org, 
 mostan <ping.mostan@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796753573; l=1646;
 i=ping.mostan@gmail.com; s=20261208; h=from:subject:message-id;
 bh=5YBbB9fI9UK8eegSYG3RGygHKge4wfKKCi3ahd0dlEw=;
 b=r5lh2U1GFWkIKcQAWXGfrfjlnGr0kBl5uTH0fBWVSliUxifHz1UdgDG6yu/Ruto0wdK7YZHlQ
 rpxy2Xh1w3dDs7iHEqYwJjef9YwMYZLP9y6GB/KaxflQTWENPyQW84s
X-Developer-Key: i=ping.mostan@gmail.com; a=ed25519;
 pk=/T051kk2k6QV6YY+aYNn4yBzsLDiZh7ftQfWcUhVi8c=
X-Endpoint-Received: by B4 Relay for ping.mostan@gmail.com/20261208 with auth_id=1806
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The HP EliteBook x360 1040 G7 (subsystem ID 103c:876d) has an ALC285
codec with mute and mic-mute LEDs driven via GPIO, but it is missing
from the quirk table, so neither LED works.

Apply ALC285_FIXUP_HP_GPIO_LED, the same fixup used by the HP EliteBook
850 G7 (103c:8724). Tested by forcing hda_model=103c:8724 on the
affected machine: both LEDs follow the playback and capture mute state.

Signed-off-by: mostan <ping.mostan@gmail.com>
---
The codec is a Realtek ALC285 with subsystem ID 0x103c876d (SOF,
sof-hda-dsp).
---
 sound/hda/codecs/realtek/alc269.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/sound/hda/codecs/realtek/alc269.c b/sound/hda/codecs/realtek/alc269.c
index d067f5b07..ec61f0f3a 100644
--- a/sound/hda/codecs/realtek/alc269.c
+++ b/sound/hda/codecs/realtek/alc269.c
@@ -8034,6 +8034,7 @@ static const struct hda_quirk alc269_fixup_tbl[] = {
 	SND_PCI_QUIRK(0x103c, 0x8736, "HP", ALC285_FIXUP_HP_GPIO_AMP_INIT),
 	SND_PCI_QUIRK(0x103c, 0x8756, "HP ENVY Laptop 13-ba0xxx", ALC245_FIXUP_HP_X360_MUTE_LEDS),
 	SND_PCI_QUIRK(0x103c, 0x8760, "HP EliteBook 8{4,5}5 G7", ALC285_FIXUP_HP_BEEP_MICMUTE_LED),
+	SND_PCI_QUIRK(0x103c, 0x876d, "HP EliteBook x360 1040 G7", ALC285_FIXUP_HP_GPIO_LED),
 	SND_PCI_QUIRK(0x103c, 0x876e, "HP ENVY x360 Convertible 13-ay0xxx", ALC245_FIXUP_HP_X360_MUTE_LEDS),
 	SND_PCI_QUIRK(0x103c, 0x877a, "HP", ALC285_FIXUP_HP_MUTE_LED),
 	SND_PCI_QUIRK(0x103c, 0x877d, "HP", ALC236_FIXUP_HP_MUTE_LED),

---
base-commit: e5f6eae012fbc6139c1919eaa0451c12347597ee
change-id: 20261208-alc269-hp-1040g7-67f47f16e191

Best regards,
--  
mostan <ping.mostan@gmail.com>

