From: =?utf-8?q?Dawid_Wr=C3=B3bel?= <me@dawidwrobel.com>
Date: Mon, 07 Dec 2026 01:34:02 +0100
Subject: [PATCH v2 3/3] ASoC: cs35l41: Skip PLL setup when PLL already runs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261207-work-cs35l41-pll-v2-v2-3-da06f19d6e5c@dawidwrobel.com>
References: <20261207-work-cs35l41-pll-v2-v2-0-da06f19d6e5c@dawidwrobel.com>
In-Reply-To: <20261207-work-cs35l41-pll-v2-v2-0-da06f19d6e5c@dawidwrobel.com>
To: David Rhodes <david.rhodes@cirrus.com>, 
 Richard Fitzgerald <rf@opensource.cirrus.com>, 
 Charles Keepax <ckeepax@opensource.cirrus.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, patches@opensource.cirrus.com, 
 =?utf-8?q?Dawid_Wr=C3=B3bel?= <me@dawidwrobel.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=1709; i=me@dawidwrobel.com;
 h=from:subject:message-id; bh=SJA7pZRMuyHYhSghAKGX+wV8prjXOShiFRRyoGGDa70=;
 b=owGbwMvMwCV2qrTGfeXVd28ZT6slMWSL/md+ei2rVOQg+0/VO7UsSil5LTtmKwhvsnyYqRCsL
 ebkZZfXUcrCIMbFICumyKKXFrTHKvjl93cvfofDzGFlAhnCwMUpABOZk8bIsHKr63f3ic6H1jS1
 /Ox7eXvW+2jLneYiV9eeXLyramV0wAOG/zFO6jIe2lVqBupRl02/ZzefaSsxPuyrlCyUqPZHYNN
 hPgA=
X-Developer-Key: i=me@dawidwrobel.com; a=openpgp;
 fpr=B64A778E0E64049A70C831C8B7B81FA12B282A92
X-Endpoint-Received: by B4 Relay for me@dawidwrobel.com/default with auth_id=901
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since "ASoC: cs35l41: Program PLL from DAI set_sysclk op", both
set_sysclk ops program the PLL. The Intel SOF and MT8189 machine
drivers, however, call *both* with the *same* clock, resulting in the
locked PLL getting opened, disabled and relocked twice.

Return early from cs35l41_set_pll() when the PLL is already enabled in
closed loop from the requested source and rate, similar to how
cs35l45_set_pll() does it.

Signed-off-by: Dawid Wróbel <me@dawidwrobel.com>
---
 sound/soc/codecs/cs35l41.c | 11 ++++++++++-
 1 file changed, 10 insertions(+), 1 deletion(-)

diff --git a/sound/soc/codecs/cs35l41.c b/sound/soc/codecs/cs35l41.c
index 54700b225b36..321970ca647d 100644
--- a/sound/soc/codecs/cs35l41.c
+++ b/sound/soc/codecs/cs35l41.c
@@ -811,7 +811,8 @@ static int cs35l41_get_clk_config(int freq)
 static int cs35l41_set_pll(struct cs35l41_private *cs35l41, int clk_id,
 			   unsigned int freq)
 {
-	int extclk_cfg, clksrc;
+	unsigned int val, pll_mask, pll_val;
+	int extclk_cfg, clksrc, ret;
 
 	switch (clk_id) {
 	case CS35L41_CLKID_SCLK:
@@ -836,6 +837,14 @@ static int cs35l41_set_pll(struct cs35l41_private *cs35l41, int clk_id,
 		return -EINVAL;
 	}
 
+	pll_mask = CS35L41_PLL_OPENLOOP_MASK | CS35L41_REFCLK_FREQ_MASK |
+		   CS35L41_PLL_CLK_EN_MASK | CS35L41_PLL_CLK_SEL_MASK;
+	pll_val = (extclk_cfg << CS35L41_REFCLK_FREQ_SHIFT) |
+		  CS35L41_PLL_CLK_EN_MASK | clksrc;
+	ret = regmap_read(cs35l41->regmap, CS35L41_PLL_CLK_CTRL, &val);
+	if (!ret && (val & pll_mask) == pll_val)
+		return 0;
+
 	regmap_update_bits(cs35l41->regmap, CS35L41_PLL_CLK_CTRL,
 			   CS35L41_PLL_OPENLOOP_MASK,
 			   1 << CS35L41_PLL_OPENLOOP_SHIFT);

-- 
2.56.1

