From: Rayen Elafrit <rayenelafrit2004@gmail.com>
Date: Sun, 20 Dec 2026 22:18:44 +0100
Subject: [PATCH] ASoC: amd: acp: add ACP70 SoundWire machine entry for ASUS
 UX3480KA
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-ux3480ka-link0-v1-1-bdfd0b2bf78c@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/x3MQQqDMBAF0KsMf21gMrVFcxXpIsSpDpYoCYog3
 r3Qd4B3oWoxrQh0oehh1daMQL4hpDnmSZ2NCARheXkRdvv5aDteovtaXtjJs1Vh9qnrExrCVvR
 j5z8c3vf9AwzHsaFgAAAA
X-Change-ID: 20261220-ux3480ka-link0-254e2001c89c
To: Vijendar Mukunda <Vijendar.Mukunda@amd.com>, 
 Venkata Prasad Potturu <venkataprasad.potturu@amd.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, Rayen Elafrit <rayenelafrit2004@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797801525; l=2823;
 i=rayenelafrit2004@gmail.com; s=20261220; h=from:subject:message-id;
 bh=pJ/1xCSMiKBUgGGYf88KJU1RjC5/XPPKBSfBAA2d2/g=;
 b=qriBXiRYbkdkFfEFfnaAcSj/DTg4Ux1a/JC83zXrrMM5EVHE9vfoptQJGTyruMcFQDRhwl28N
 bghYCOXalBbCbLpDPEzH/AiqwUqaklBcASiGyOHsX2kWlkcoujREE0p
X-Developer-Key: i=rayenelafrit2004@gmail.com; a=ed25519;
 pk=CbstSRn6X96OfrPtdJJb2OeFe5OAvNBf69buLvYvrvw=
X-Endpoint-Received: by B4 Relay for rayenelafrit2004@gmail.com/20261220 with auth_id=1942
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The ASUS Zenbook 14 (UX3480KA) has an RT721 and two TAS2783 amps on
link 0 with unique IDs 0x8 and 0xB. The existing RT721 and TAS2783
entries only describe this layout on link 1, so no machine matches and
no sound card is created.

Add a link 0 entry with the RT721 limited to its jack and DMIC
endpoints and the two TAS2783 amps providing the left and right
speakers.

Tested on a Zenbook 14 UX3480KA (BIOS UX3480KA.303) with this entry on
top of v7.3.9. The amd-soundwire card is created, both speakers play
with correct left and right channels and the internal microphone is
listed by PipeWire. Headphone jack insertion is not detected yet, which
looks like a separate issue.

Link: https://github.com/omacom/omarchy/issues/22972
Signed-off-by: Rayen Elafrit <rayenelafrit2004@gmail.com>
---
 sound/soc/amd/acp/amd-acp70-acpi-match.c | 40 ++++++++++++++++++++++++++++++++
 1 file changed, 40 insertions(+)

diff --git a/sound/soc/amd/acp/amd-acp70-acpi-match.c b/sound/soc/amd/acp/amd-acp70-acpi-match.c
index 951d582d8e2c..0fd225765b4a 100644
--- a/sound/soc/amd/acp/amd-acp70-acpi-match.c
+++ b/sound/soc/amd/acp/amd-acp70-acpi-match.c
@@ -761,6 +761,41 @@ static const struct snd_soc_acpi_link_adr acp70_rt721_l1u0_tas2783x2_l1u8b[] = {
 	{}
 };
 
+static const struct snd_soc_acpi_adr_device rt721_l0u0_tas2783x2_l0u8b_adr[] = {
+	{
+		.adr = 0x000030025D072101ull,
+		/*
+		 * On this platform speakers are provided by two TAS2783 amps.
+		 * Keep rt721 as UAJ + DMIC only.
+		 */
+		.num_endpoints = ARRAY_SIZE(jack_dmic_endpoints),
+		.endpoints = jack_dmic_endpoints,
+		.name_prefix = "rt721",
+	},
+	{
+		.adr = 0x0000380102000001ull,
+		.num_endpoints = 1,
+		.endpoints = &spk_l_endpoint,
+		.name_prefix = "tas2783-1",
+	},
+	{
+		.adr = 0x00003B0102000001ull,
+		.num_endpoints = 1,
+		.endpoints = &spk_r_endpoint,
+		.name_prefix = "tas2783-2",
+	},
+};
+
+/* ASUS Zenbook 14 UX3480KA */
+static const struct snd_soc_acpi_link_adr acp70_rt721_l0u0_tas2783x2_l0u8b[] = {
+	{
+		.mask = BIT(0),
+		.num_adr = ARRAY_SIZE(rt721_l0u0_tas2783x2_l0u8b_adr),
+		.adr_d = rt721_l0u0_tas2783x2_l0u8b_adr,
+	},
+	{}
+};
+
 static const struct snd_soc_acpi_adr_device rt712_vb_l1u0_adr[] = {
 	{
 		.adr = 0x000130025D071201ull,
@@ -1063,6 +1098,11 @@ struct snd_soc_acpi_mach snd_soc_acpi_amd_acp70_sdw_machines[] = {
 		.links = acp70_tas2783x2_l0u8b_rt721_l1u0,
 		.drv_name = "amd_sdw",
 	},
+	{
+		.link_mask = BIT(0),
+		.links = acp70_rt721_l0u0_tas2783x2_l0u8b,
+		.drv_name = "amd_sdw",
+	},
 	{
 		.link_mask = BIT(1),
 		.links = acp70_rt721_only,

---
base-commit: 649e54c0362dfeaec1a2cd8d41331ffc93a471d4
change-id: 20261220-ux3480ka-link0-254e2001c89c

Best regards,
-- 
Rayen Elafrit <rayenelafrit2004@gmail.com>

