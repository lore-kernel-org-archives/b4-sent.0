From: Devon Openheim <devopenm@proton.me>
Subject: [PATCH 0/2] ASoC: qcom: apq8016_sbc: support external I2S codecs
 on QDSP6
Date: Thu, 10 Dec 2026 08:54:57 +0100
Message-Id: <20261210-apq8016-sbc-ext-codec-v1-0-99401bdd1121@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ6CQAxA0auQrm0yLcmgXsW4GDpV6wJwioaEc
 HdGXb7F/yu4FlOHc7NC0Y+5jUMFHRqQRxruipargQNHYgqYptcxUETvBXWZUcasgh1HTq1kpe4
 EtZ2K3mz5fS/Xv/3dP1Xm7wy2bQftfleaeQAAAA==
X-Change-ID: 20261210-apq8016-sbc-ext-codec-7262a3cde179
To: Srinivas Kandagatla <srini@kernel.org>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 Stephan Gerhold <stephan@gerhold.net>, Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796889298; l=1000;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=zY+Aycbuw7Ax1uOC7AR1wSqIw9AcLv4Qg75xaTPaNPU=;
 b=9mQsqvVOIrSVu9TmXWs4dculeyLO6nsby5iTG4s5BYt4H0ZVYr7gF+5w+9OyygLkenPdTLOSk
 YZey2v7S4ZGCBCTlj+nXoDe91jW5BkxwVgpi8di9KNdl2D9ZxxJCqdt
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series allows external I2S codecs to be used with the QDSP6
path in apq8016_sbc on MSM8916/APQ8016:

- Only set the default 9.6 MHz MCLK on the internal
  qcom,msm8916-wcd-digital-codec, instead of failing with -EINVAL
  on external codecs implementing .set_sysclk.
- Configure each codec DAI on QDSP6 with
  SND_SOC_DAIFMT_CBC_CFC | SND_SOC_DAIFMT_NB_NF | SND_SOC_DAIFMT_I2S
  and MI2S_BCLK_RATE, ignoring -ENOTSUPP for codecs without these
  callbacks.

Signed-off-by: Devon Openheim <devopenm@proton.me>
---
Devon Openheim (2):
      ASoC: qcom: apq8016_sbc: only set default MCLK on internal codec
      ASoC: qcom: apq8016_sbc: configure codec DAI format and BCLK on QDSP6

 sound/soc/qcom/apq8016_sbc.c | 35 ++++++++++++++++++++++++++++++-----
 1 file changed, 30 insertions(+), 5 deletions(-)
---
base-commit: 36727e33dc6a7655d52370afb22696a0b418d70c
change-id: 20261210-apq8016-sbc-ext-codec-7262a3cde179

Best regards,
--  
Devon Openheim <devopenm@proton.me>

