From: Devon Openheim <devopenm@proton.me>
Date: Wed, 09 Dec 2026 09:03:33 +0100
Subject: [PATCH] ASoC: qcom: apq8016_sbc: decrement mi2s_clk_count on
 startup failure
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-apq8016-sbc-clk-count-fix-v1-1-4c1449d6f90a@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ6CMBCF4auQWTtJW7RRr2Jc0OkAo6ZgB4wJ4
 e5WWH4vef8CyllY4VotkPkjKkMqsIcKqG9SxyixGJxx3jpzwWZ8n431qIGQXk+kYU4TtvLFUx1
 sfYxtpOCh/MfMZd7at/tuncODafoHYV1/CTUHVn0AAAA=
X-Change-ID: 20261209-apq8016-sbc-clk-count-fix-53b134dfdcb6
To: Srinivas Kandagatla <srini@kernel.org>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 Stephan Gerhold <stephan@gerhold.net>, Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796803415; l=1622;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=KN6fdyGKuCHrea/c8cCvQw0KILiTz3/HL5uotdmMK3c=;
 b=xmLRttgSDXcE8lgIi9zlqMZ0paU+JGlWmMm18n2wVP1CKBKbvPWYgH2XM7Oc/tapBvrE921gp
 w1XuLTJXo5vAXQmkyp++1AGZUkJiW4E+VlhGiJrSXqMlYPgFHHcG257
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

msm8916_qdsp6_startup() increments mi2s_clk_count[mi2s] before calling
snd_soc_dai_set_sysclk() to enable LPAIF_BIT_CLK. However, ASoC does not
call ops->shutdown() when ops->startup() returns an error:
snd_soc_link_startup() only marks the substream as started on success,
and the rollback path in snd_soc_link_shutdown() returns early when
that mark is absent.

As a result, a failed first enable leaves mi2s_clk_count[mi2s] leaked
at 1. Subsequent startup() calls then increment it to 2, hit the
"> 1" early return, and incorrectly skip enabling LPAIF_BIT_CLK.

Decrement mi2s_clk_count[mi2s] when enabling the clock fails, so a
later startup() can retry enabling it.

Fixes: a78a42fb48b8 ("ASoC: qcom: apq8016_sbc: Allow routing audio through QDSP6")
Signed-off-by: Devon Openheim <devopenm@proton.me>
---
 sound/soc/qcom/apq8016_sbc.c | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/sound/soc/qcom/apq8016_sbc.c b/sound/soc/qcom/apq8016_sbc.c
index c12b699f9..9677bf4c0 100644
--- a/sound/soc/qcom/apq8016_sbc.c
+++ b/sound/soc/qcom/apq8016_sbc.c
@@ -206,8 +206,10 @@ static int msm8916_qdsp6_startup(struct snd_pcm_substream *substream)
 		return 0;
 
 	ret = snd_soc_dai_set_sysclk(cpu_dai, LPAIF_BIT_CLK, MI2S_BCLK_RATE, 0);
-	if (ret)
+	if (ret) {
 		dev_err(card->dev, "Failed to enable LPAIF bit clk: %d\n", ret);
+		data->mi2s_clk_count[mi2s]--;
+	}
 	return ret;
 }
 

---
base-commit: 36727e33dc6a7655d52370afb22696a0b418d70c
change-id: 20261209-apq8016-sbc-clk-count-fix-53b134dfdcb6

Best regards,
--  
Devon Openheim <devopenm@proton.me>

