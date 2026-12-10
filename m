From: Fabricio Akio <fabricioakio@gmail.com>
Date: Thu, 10 Dec 2026 13:32:08 -0300
Subject: [PATCH v2 1/7] ASoC: codecs: cs47l35: Add a Kconfig prompt
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-madera-slimbus-v2-1-dab7c9fbcab1@gmail.com>
References: <20261210-madera-slimbus-v2-0-dab7c9fbcab1@gmail.com>
In-Reply-To: <20261210-madera-slimbus-v2-0-dab7c9fbcab1@gmail.com>
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Charles Keepax <ckeepax@opensource.cirrus.com>, 
 Richard Fitzgerald <rf@opensource.cirrus.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, patches@opensource.cirrus.com, 
 Lee Jones <lee@kernel.org>, David Rhodes <david.rhodes@cirrus.com>, 
 Srinivas Kandagatla <srini@kernel.org>
Cc: linux-sound@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, mfd@lists.linux.dev, 
 linux-arm-msm@vger.kernel.org, Fabricio Akio <fabricioakio@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796920329; l=903;
 i=fabricioakio@gmail.com; s=20260928; h=from:subject:message-id;
 bh=r1Gvh67pK0XisYGrvnTy+rPfNlDc7uABYrhRJzb9npQ=;
 b=OIXWVlHM8BdgG21T0rSLbQVq6g1KF9nKQ6oM2oBt5m4lwMTYrVxDUYiPg/m5UaKUyH2dcx45U
 22YB5c3IkzlBVqiMnDjmdtln8yfOWVBSGTENvFBVEcgvgXh1a5FVPSF
X-Developer-Key: i=fabricioakio@gmail.com; a=ed25519;
 pk=TlMUT8bPI/ZQzp2q24BIQTb2qSx/jdUTBlGEXIRCm54=
X-Endpoint-Received: by B4 Relay for fabricioakio@gmail.com/20260928 with auth_id=1076
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

SND_SOC_CS47L35 has no prompt and no machine driver selects it, so the
driver can only be built through SND_SOC_ALL_CODECS. Give it a prompt,
for boards using a machine driver shared between codecs.

Signed-off-by: Fabricio Akio <fabricioakio@gmail.com>
---
SND_SOC_CS47L15, CS47L85, CS47L90 and CS47L92 have no prompt either.
They are left as they are: I have none of those chips to test with.

v2: no change.
---
 sound/soc/codecs/Kconfig | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/sound/soc/codecs/Kconfig b/sound/soc/codecs/Kconfig
index bc3f6a51cf7d..977243955442 100644
--- a/sound/soc/codecs/Kconfig
+++ b/sound/soc/codecs/Kconfig
@@ -1141,7 +1141,7 @@ config SND_SOC_CS47L24
 	select SND_SOC_WM_ADSP
 
 config SND_SOC_CS47L35
-	tristate
+	tristate "Cirrus Logic CS47L35 CODEC"
 	depends on MFD_CS47L35
 
 config SND_SOC_CS47L85

-- 
2.56.1

