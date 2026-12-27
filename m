From: Julien Roncaglia <fox@vbfox.net>
Date: Sun, 27 Dec 2026 02:53:25 +0100
Subject: [PATCH] ALSA: hda/cirrus: Control SPDIF out pin on MacBookPro 11,5
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-mbp115-spdif-v1-1-abe9390226b9@vbfox.net>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIyNz3dykAkNDU93igpTMNN1Ek2RDM3MzU3NzMwsloJaCotS0zAqwcdG
 xEH5xaVJWanIJyAyl2loAMhQD8XAAAAA=
X-Change-ID: 20261227-mbp115-spdif-a4c167657768
To: Takashi Iwai <tiwai@suse.com>, Jaroslav Kysela <perex@perex.cz>
Cc: linux-sound@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Julien Roncaglia <fox@vbfox.net>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798336482; l=1561;
 i=fox@vbfox.net; s=kernel-20261227; h=from:subject:message-id;
 bh=WL5LYvkrfu5NOojOKf5R6H8GBlk3M7LzbirYVMr6z4g=;
 b=tecU5ppxpR5+p7bXbLWoAgDUpiSV65Zzl8RjcIqFSSkW1al9G7WwREvPzku5aDs/V1wPR2/dP
 qkxzSVEXFjZA1qmdkQ1XZBeIRZM13gHLXKovj85YT2j1qq/rcmSG0Z8
X-Developer-Key: i=fox@vbfox.net; a=ed25519;
 pk=Uje0WVvYdrVtXHPZDuif3Wb1rOmIYV3nbBn7qOeiRq8=
X-Endpoint-Received: by B4 Relay for fox@vbfox.net/kernel-20261227 with auth_id=2003
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MacBookPro 11,5 (CS4208, codec SSID 0x106b8000) has the same problem
as the MacBookPro 11,1 had: it is missing from cs4208_mac_fixup_tbl, so the
"IEC958 Playback Switch" does not touch the SPDIF pin (0x21). Its pin
control stays at PIN_OUT with the switch off, and the red optical light
in the headphone jack turns on whenever the codec is powered up, even
with nothing plugged in.

Apply the CS4208_MBP11 fixup to this model as well.

Tested with model=mbp11 on a MacBookPro11,5: with the IEC958 switch off,
the pin control is now cleared and the light stays off, also after
suspend/resume, while speakers, headphones and mic still work.

Assisted-by: Claude:claude-opus-5-6
Signed-off-by: Julien Roncaglia <fox@vbfox.net>
---
 sound/hda/codecs/cirrus/cs420x.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/sound/hda/codecs/cirrus/cs420x.c b/sound/hda/codecs/cirrus/cs420x.c
index 160c4e10714e..34ccbfae5fcb 100644
--- a/sound/hda/codecs/cirrus/cs420x.c
+++ b/sound/hda/codecs/cirrus/cs420x.c
@@ -584,6 +584,7 @@ static const struct hda_quirk cs4208_mac_fixup_tbl[] = {
 	SND_PCI_QUIRK(0x106b, 0x7800, "MacPro 6,1", CS4208_MACMINI),
 	SND_PCI_QUIRK(0x106b, 0x7b00, "MacBookPro 12,1", CS4208_MBP11),
 	SND_PCI_QUIRK(0x106b, 0x7f00, "iMac 16,1", CS4208_MBP11),
+	SND_PCI_QUIRK(0x106b, 0x8000, "MacBookPro 11,5", CS4208_MBP11),
 	{} /* terminator */
 };
 

---
base-commit: e98de5351ed1f153c653cd434b09554201607764
change-id: 20261227-mbp115-spdif-a4c167657768

Best regards,
--  
Julien Roncaglia <fox@vbfox.net>

