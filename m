From: =?utf-8?q?Dawid_Wr=C3=B3bel?= <me@dawidwrobel.com>
Date: Mon, 07 Dec 2026 01:16:34 +0100
Subject: [PATCH 1/3] ASoC: cs35l41: Factor out PLL setup
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261207-work-cs35l41-pll-v2-v1-1-0ac348a53886@dawidwrobel.com>
References: <20261207-work-cs35l41-pll-v2-v1-0-0ac348a53886@dawidwrobel.com>
In-Reply-To: <20261207-work-cs35l41-pll-v2-v1-0-0ac348a53886@dawidwrobel.com>
To: David Rhodes <david.rhodes@cirrus.com>, 
 Richard Fitzgerald <rf@opensource.cirrus.com>, 
 Charles Keepax <ckeepax@opensource.cirrus.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, patches@opensource.cirrus.com, 
 =?utf-8?q?Dawid_Wr=C3=B3bel?= <me@dawidwrobel.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=1569; i=me@dawidwrobel.com;
 h=from:subject:message-id; bh=CEKqYq8v2zngrXCokpTEUXnL3FXdpfaeuc/fbpqUbqk=;
 b=owGbwMvMwCV2qrTGfeXVd28ZT6slMWSL/nr2Iv2sArOquf675OgJug/9NZdMjmgK5Ntmtvtt4
 pPNC1kZO0pZGMS4GGTFFFn00oL2WAW//P7uxe9wmDmsTCBDGLg4BWAiZusY/hkrzJNMtpksZecX
 xTKZWS+TL83p2/8zX57v0pD56HvxRQXDb/a6be/lv4c+u73p34afy859kSp52HNl7arSqaott7T
 2ebADAA==
X-Developer-Key: i=me@dawidwrobel.com; a=openpgp;
 fpr=B64A778E0E64049A70C831C8B7B81FA12B282A92
X-Endpoint-Received: by B4 Relay for me@dawidwrobel.com/default with auth_id=901
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The PLL is programmed inline in cs35l41_component_set_sysclk(), so the
DAI set_sysclk op cannot reuse it.

Move the PLL setup into cs35l41_set_pll() and call it from the
component set_sysclk op. No functional change.

Signed-off-by: Dawid Wróbel <me@dawidwrobel.com>
---
 sound/soc/codecs/cs35l41.c | 15 +++++++++++----
 1 file changed, 11 insertions(+), 4 deletions(-)

diff --git a/sound/soc/codecs/cs35l41.c b/sound/soc/codecs/cs35l41.c
index 0e40444a1003..ac3c9b581a0e 100644
--- a/sound/soc/codecs/cs35l41.c
+++ b/sound/soc/codecs/cs35l41.c
@@ -808,11 +808,9 @@ static int cs35l41_get_clk_config(int freq)
 	return -EINVAL;
 }
 
-static int cs35l41_component_set_sysclk(struct snd_soc_component *component,
-					int clk_id, int source,
-					unsigned int freq, int dir)
+static int cs35l41_set_pll(struct cs35l41_private *cs35l41, int clk_id,
+			   unsigned int freq)
 {
-	struct cs35l41_private *cs35l41 = snd_soc_component_get_drvdata(component);
 	int extclk_cfg, clksrc;
 
 	switch (clk_id) {
@@ -859,6 +857,15 @@ static int cs35l41_component_set_sysclk(struct snd_soc_component *component,
 	return 0;
 }
 
+static int cs35l41_component_set_sysclk(struct snd_soc_component *component,
+					int clk_id, int source,
+					unsigned int freq, int dir)
+{
+	struct cs35l41_private *cs35l41 = snd_soc_component_get_drvdata(component);
+
+	return cs35l41_set_pll(cs35l41, clk_id, freq);
+}
+
 static int cs35l41_dai_set_sysclk(struct snd_soc_dai *dai,
 				  int clk_id, unsigned int freq, int dir)
 {

-- 
2.56.1

