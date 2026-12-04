From: GitMcSwig <GitMcSwig@gmail.com>
Date: Fri, 04 Dec 2026 20:31:06 +0000
Subject: [PATCH] ALSA: hda/realtek: Fix woofers on Dell Inspiron 16 7640
 2-in-1
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261204-dell-7640-woofers-v1-1-4366d1074041@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3MTQqAIBBA4avErBtQk4SuEi38mWogNBQqkO6et
 PwW71UolJkKTF2FTBcXTrFB9h343caNkEMzKKFGqYTGQMeBZtQC75RWygXlYJ2WyhvvDLTuzLT
 y8z/n5X0/K5XWUWMAAAA=
X-Change-ID: 20261204-dell-7640-woofers-13ab412c7cb7
To: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, GitMcSwig <GitMcSwig@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796416282; l=3125;
 i=GitMcSwig@gmail.com; s=20261204; h=from:subject:message-id;
 bh=eyhsehoyjpdGtDfJKHqR0/d+XRiAmFuLFrxHd5AmjD0=;
 b=Klosd4ALsp9+GQQz0G9TQS2eJ/D0W9cx378JMa1UDM3UiJ54s4kOUM5DWuVuG1BTd6ftL1xM/
 xjXkWjt6uAND3AhoJmXNaMxfdjxjeobkMvxF3fDNxp3fk48LH8M+shC
X-Developer-Key: i=GitMcSwig@gmail.com; a=ed25519;
 pk=jlzhjRcoT66PkdXooHn7jApHBhMrIYPnioybYJ7wup4=
X-Endpoint-Received: by B4 Relay for GitMcSwig@gmail.com/20261204 with auth_id=1745
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Dell Inspiron 16 7640 2-in-1 (SSID 1028:0c96) drives its woofers
from pin 0x17 through two TAS2781 amps. ALC295_FIXUP_DELL_TAS2781_I2C
chains to ALC289_FIXUP_DUAL_SPK, which ties pin 0x17 to DAC 0x02, and
the woofers stay silent.

Keep the TAS2781 binding but chain to
ALC295_FIXUP_DELL_INSPIRON_TOP_SPEAKERS, which puts pin 0x17 on DAC 0x03
as on the earlier Inspiron 16 Plus 7620/7630. All four speakers then
play. Also replace the "Dell Polaris 2in1" codename with the model name.

Fixes: ec8f26092e52 ("ALSA: hda/realtek: Add ALC295 Dell TAS2781 I2C fixup")
Cc: stable@vger.kernel.org
Signed-off-by: GitMcSwig <GitMcSwig@gmail.com>
---
Tested on the 7640 2-in-1 with 7.3.4 and 7.3.6: all four speakers,
volume, mute and headphone auto-mute work. 1028:0c94 ("Dell Polaris 3
metal") uses the same fixup and may need this too, but I have no way to
test it.

With this routing the generic parser exposes the woofers as "Front"
(volume) / "Speaker" (switch) and the main speakers as "Bass Speaker".
Master drives both, so it works as is, but I can rework it with a
dedicated fixup if you'd prefer clearer names.
---
 sound/hda/codecs/realtek/alc269.c | 9 ++++++++-
 1 file changed, 8 insertions(+), 1 deletion(-)

diff --git a/sound/hda/codecs/realtek/alc269.c b/sound/hda/codecs/realtek/alc269.c
index a4b433387..f2d6fdd64 100644
--- a/sound/hda/codecs/realtek/alc269.c
+++ b/sound/hda/codecs/realtek/alc269.c
@@ -4594,6 +4594,7 @@ enum {
 	ALC287_FIXUP_ASUS_ALLY_X_SPEAKER,
 	ALC287_FIXUP_ASUS_ALLY_X_I2C,
 	ALC295_FIXUP_DELL_TAS2781_I2C,
+	ALC295_FIXUP_DELL_TAS2781_I2C_TOP_SPK,
 	ALC245_FIXUP_TAS2781_SPI_2,
 	ALC287_FIXUP_TXNW2781_I2C,
 	ALC287_FIXUP_TXNW2781_I2C_ASUS,
@@ -6312,6 +6313,12 @@ static const struct hda_fixup alc269_fixups[] = {
 		.chained = true,
 		.chain_id = ALC289_FIXUP_DUAL_SPK
 	},
+	[ALC295_FIXUP_DELL_TAS2781_I2C_TOP_SPK] = {
+		.type = HDA_FIXUP_FUNC,
+		.v.func = tas2781_fixup_tias_i2c,
+		.chained = true,
+		.chain_id = ALC295_FIXUP_DELL_INSPIRON_TOP_SPEAKERS
+	},
 	[ALC294_FIXUP_ASUS_GU502_PINS] = {
 		.type = HDA_FIXUP_PINS,
 		.v.pins = (const struct hda_pintbl[]) {
@@ -7769,7 +7776,7 @@ static const struct hda_quirk alc269_fixup_tbl[] = {
 	SND_PCI_QUIRK(0x1028, 0x0c4d, "Dell", ALC287_FIXUP_CS35L41_I2C_4),
 	SND_PCI_QUIRK(0x1028, 0x0c90, "Alienware x16 R2", ALC289_FIXUP_DUAL_SPK),
 	SND_PCI_QUIRK(0x1028, 0x0c94, "Dell Polaris 3 metal", ALC295_FIXUP_DELL_TAS2781_I2C),
-	SND_PCI_QUIRK(0x1028, 0x0c96, "Dell Polaris 2in1", ALC295_FIXUP_DELL_TAS2781_I2C),
+	SND_PCI_QUIRK(0x1028, 0x0c96, "Dell Inspiron 16 7640 2-in-1", ALC295_FIXUP_DELL_TAS2781_I2C_TOP_SPK),
 	SND_PCI_QUIRK(0x1028, 0x0cbd, "Dell Oasis 13 CS MTL-U", ALC289_FIXUP_DELL_CS35L41_SPI_2),
 	SND_PCI_QUIRK(0x1028, 0x0cbe, "Dell Oasis 13 2-IN-1 MTL-U", ALC289_FIXUP_DELL_CS35L41_SPI_2),
 	SND_PCI_QUIRK(0x1028, 0x0cbf, "Dell Oasis 13 Low Weight MTU-L", ALC289_FIXUP_DELL_CS35L41_SPI_2),

---
base-commit: 9cef9067672e1bdd71b397264d03515ffed099f7
change-id: 20261204-dell-7640-woofers-13ab412c7cb7

Best regards,
-- 
GitMcSwig <GitMcSwig@gmail.com>

