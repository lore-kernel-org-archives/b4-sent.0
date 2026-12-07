From: =?utf-8?q?Dawid_Wr=C3=B3bel?= <me@dawidwrobel.com>
Date: Mon, 07 Dec 2026 01:34:01 +0100
Subject: [PATCH v2 2/3] ASoC: cs35l41: Program PLL from DAI set_sysclk op
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261207-work-cs35l41-pll-v2-v2-2-da06f19d6e5c@dawidwrobel.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1396; i=me@dawidwrobel.com;
 h=from:subject:message-id; bh=YKrnfl0wMfifPN61EAApVYjyvDN/f6HsAYipHkCAHh4=;
 b=owGbwMvMwCV2qrTGfeXVd28ZT6slMWSL/mfuyk+46aPWzNl+6mjx7RNuhp5GKxdfKY/LepGw6
 VHP/OfBHaUsDGJcDLJiiix6aUF7rIJffn/34nc4zBxWJpAhDFycAjCR4zMZGVoZt7AtT++6djKU
 9dGm7rk/d3+b0Po+88CC0JkXl51/vmoBI8N1AZ9D8lHrXohyMJ8u2Va9bc2mCwabnTec2GKQdpl
 D1YcPAA==
X-Developer-Key: i=me@dawidwrobel.com; a=openpgp;
 fpr=B64A778E0E64049A70C831C8B7B81FA12B282A92
X-Endpoint-Received: by B4 Relay for me@dawidwrobel.com/default with auth_id=901
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The component set_sysclk op programs the PLL, whereas the DAI
set_sysclk op leaves the PLL untouched and configures only the FS
monitor. As a result, a machine driver that calls only
snd_soc_dai_set_sysclk() on the codec DAI ends up leaving the PLL at
its 32.768 kHz reset default, so PLL_UNLOCK stays raised, PUP_DONE
never asserts, and the amplifier remains silent.

Program the PLL from the DAI set_sysclk op too, similar to how cs35l45
already does it.

Signed-off-by: Dawid Wróbel <me@dawidwrobel.com>
---
 sound/soc/codecs/cs35l41.c | 6 +++++-
 1 file changed, 5 insertions(+), 1 deletion(-)

diff --git a/sound/soc/codecs/cs35l41.c b/sound/soc/codecs/cs35l41.c
index ac3c9b581a0e..54700b225b36 100644
--- a/sound/soc/codecs/cs35l41.c
+++ b/sound/soc/codecs/cs35l41.c
@@ -873,7 +873,7 @@ static int cs35l41_dai_set_sysclk(struct snd_soc_dai *dai,
 	unsigned int fs1_val;
 	unsigned int fs2_val;
 	unsigned int val;
-	int fsindex;
+	int fsindex, ret;
 
 	fsindex = cs35l41_get_fs_mon_config_index(freq);
 	if (fsindex < 0) {
@@ -883,6 +883,10 @@ static int cs35l41_dai_set_sysclk(struct snd_soc_dai *dai,
 
 	dev_dbg(cs35l41->dev, "Set DAI sysclk %d\n", freq);
 
+	ret = cs35l41_set_pll(cs35l41, clk_id, freq);
+	if (ret)
+		return ret;
+
 	if (freq <= 6144000) {
 		/* Use the lookup table */
 		fs1_val = cs35l41_fs_mon[fsindex].fs1;

-- 
2.56.1

