From: Devon Openheim <devopenm@proton.me>
Date: Wed, 09 Dec 2026 13:04:37 +0100
Subject: [PATCH v3] ASoC: qcom: apq8016_sbc: fix mi2s_clk_count leak on
 startup failure
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-apq8016-sbc-clk-count-fix-v3-1-5bd10ef1b827@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42NzQ6CMBAGX8X07Jq2C4iefA/jgZZF6k+LLRAN4
 d1t8eSN42y+nZlYIG8osONmYp5GE4yzEXC7Ybqt7JXA1JGZ5LIQkh+g6l4lFwUEpUE/7qDdYHt
 ozBtyVAKzuqm1Klj87zzF8+I+X34cBnUj3SdhWrQm9M5/lvgo0m5NZxQgoMoRRaOorJU6dd71z
 u6exFJnlKtNMpoy4hVqLPeEf6Z5nr8ZiecmHgEAAA==
X-Change-ID: 20261209-apq8016-sbc-clk-count-fix-53b134dfdcb6
To: Srinivas Kandagatla <srini@kernel.org>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 Stephan Gerhold <stephan@gerhold.net>, 
 Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, 
 Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796817877; l=2618;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=VDXycgCUbmC09haNYfAzT1h+kOqq9OcHQfxtg2nlHrE=;
 b=dTmWEPZXQUEcLJLSvj9sumFk/oDKZ//zXs9YUquK+i1BKIjqDmFB4/7uIEoRlM/nuuOQp/s0o
 1OKEUe5y4quBJMCXTJghowieX2gKvcz0zkJTLVgyqjb6N08zXshGY/q
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

msm8916_qdsp6_startup() incremented mi2s_clk_count[mi2s] before
calling snd_soc_dai_set_sysclk() to enable LPAIF_BIT_CLK. However,
ASoC does not call ops->shutdown() when ops->startup() returns an
error: snd_soc_link_startup() only marks the substream as started on
success, and the rollback path in snd_soc_link_shutdown() returns
early when that mark is absent.

As a result, a failed first enable leaves mi2s_clk_count[mi2s] leaked
at 1. Subsequent startup() calls then increment it to 2, hit the
"> 1" early return, and incorrectly skip enabling LPAIF_BIT_CLK.

When mi2s_clk_count[mi2s] is non-zero, increment it and return early.
Otherwise, call snd_soc_dai_set_sysclk() and increment the counter only
after it succeeds, so a failed enable does not leak the count and a
later startup() can retry enabling the clock.

Fixes: a78a42fb48b8 ("ASoC: qcom: apq8016_sbc: Allow routing audio through QDSP6")
Signed-off-by: Devon Openheim <devopenm@proton.me>
---
Changes in v3:
- Keep the early-return flow for already-enabled clocks (Konrad Dybcio)
- Add a blank line before return statements (Konrad Dybcio)
- Drop inappropriate Suggested-by tag (Konrad Dybcio)
- Link to v2: https://lore.kernel.org/r/20261209-apq8016-sbc-clk-count-fix-v2-1-4e0a3c387e3b@proton.me

Changes in v2:
- Move the mi2s_clk_count increment after snd_soc_dai_set_sysclk() succeeds instead of decrementing on failure (Konrad Dybcio)
- Link to v1: https://lore.kernel.org/r/20261209-apq8016-sbc-clk-count-fix-v1-1-a5331fbe8dbb@proton.me
---
 sound/soc/qcom/apq8016_sbc.c | 14 +++++++++++---
 1 file changed, 11 insertions(+), 3 deletions(-)

diff --git a/sound/soc/qcom/apq8016_sbc.c b/sound/soc/qcom/apq8016_sbc.c
index c12b699f9..44767fbae 100644
--- a/sound/soc/qcom/apq8016_sbc.c
+++ b/sound/soc/qcom/apq8016_sbc.c
@@ -202,13 +202,21 @@ static int msm8916_qdsp6_startup(struct snd_pcm_substream *substream)
 	if (mi2s < 0)
 		return mi2s;
 
-	if (++data->mi2s_clk_count[mi2s] > 1)
+	if (data->mi2s_clk_count[mi2s]) {
+		data->mi2s_clk_count[mi2s]++;
+
 		return 0;
+	}
 
 	ret = snd_soc_dai_set_sysclk(cpu_dai, LPAIF_BIT_CLK, MI2S_BCLK_RATE, 0);
-	if (ret)
+	if (ret) {
 		dev_err(card->dev, "Failed to enable LPAIF bit clk: %d\n", ret);
-	return ret;
+		return ret;
+	}
+
+	data->mi2s_clk_count[mi2s]++;
+
+	return 0;
 }
 
 static void msm8916_qdsp6_shutdown(struct snd_pcm_substream *substream)

---
base-commit: 36727e33dc6a7655d52370afb22696a0b418d70c
change-id: 20261209-apq8016-sbc-clk-count-fix-53b134dfdcb6

Best regards,
--  
Devon Openheim <devopenm@proton.me>

