From: Yong Zhang <zy349931@163.com>
Date: Mon, 14 Dec 2026 10:17:23 +0800
Subject: [PATCH v5] ASoC: qcom: q6apm: drop the unused SPF state query from
 probe
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-q6apm-silent-v5-1-2cadb06d5ec3@163.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/33MywrCMBBA0V8Js+5I85jQduV/iIskjTZgHyYlK
 CX/Lu3GlW4v3LNB8jH4BB3bIPocUpgn6BhVDNxgprvH0EPHQNRCc8EVPrVZRkzh4acVTa8sERl
 JxKFisER/C6+Du1wrBkNI6xzfh57lXn9AWSJH65uenLHW6ubMtTy5eYSdyerfqpCjI6WNkG1dq
 /a7llI+QSxpbOEAAAA=
X-Change-ID: 20261214-q6apm-silent-ad4b555a3551
To: broonie@kernel.org, srini@kernel.org, andersson@kernel.org
Cc: linux-kernel@vger.kernel.org, Yong Zhang <zy349931@163.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797214644; l=1772;
 i=zy349931@163.com; s=20261214; h=from:subject:message-id;
 bh=1alyGW99JYVFJML0K+4FtTO46aYfqEKQwesQNuROnhA=;
 b=WVwZBJJ7p92rpuXRHohLiVQZxA4Ea9PX8kkjCuTHcjHLyctci2FT8ZdW8eilbnu3XJ6/azAp1
 2+T6DpelnHYCqkXFeUNvinpJJkdTuLeyFeL9niX4omRfzHE2MtER/Rc
X-Developer-Key: i=zy349931@163.com; a=ed25519;
 pk=hK76ZUNMQCDoS1asHLzFDYD4z4nK3TOXKcb30dSPTVI=
X-Endpoint-Received: by B4 Relay for zy349931@163.com/20261214 with auth_id=1867
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

apm_probe() sends APM_CMD_GET_SPF_STATE and ignores the result.  The
query is also the DSP readiness check in q6apm_is_adsp_ready(), which is
called from prm_probe() and always queries the DSP fresh, so the probe
call only adds a five second wait while the DSP is still booting and
delays the child services that are probed after q6apm.

Drop the unused query.  The readiness check keeps its own query and,
with the APR service callback installed during probe, receives the reply
instead of timing out.

Tested on the Xiaomi Pad 6S Pro (sm8550): the boot no longer waits for
the timeout and the sound card still comes up.

Signed-off-by: Yong Zhang <zy349931@163.com>
---
Changes in v5:
- EDITME: describe what is new in this series revision.
- EDITME: use bulletpoints and terse descriptions.
- Link to v4: https://lore.kernel.org/r/20261214-q6apm-silent-v4-1-c546a2390049@163.com

Changes in v4:
- EDITME: describe what is new in this series revision.
- EDITME: use bulletpoints and terse descriptions.
- Link to v3: https://lore.kernel.org/r/20261214-q6apm-silent-v3-1-be8d5cabbb68@163.com
---
 sound/soc/qcom/qdsp6/q6apm.c | 1 -
 1 file changed, 1 deletion(-)

diff --git a/sound/soc/qcom/qdsp6/q6apm.c b/sound/soc/qcom/qdsp6/q6apm.c
index 4cb597d73..852316f75 100644
--- a/sound/soc/qcom/qdsp6/q6apm.c
+++ b/sound/soc/qcom/qdsp6/q6apm.c
@@ -906,7 +906,6 @@ static int apm_probe(gpr_device_t *gdev)
 	dev_set_drvdata(dev, apm);
 	g_apm = apm;
 
-	q6apm_get_apm_state(apm);
 
 	ret = snd_soc_register_component(dev, &q6apm_audio_component, NULL, 0);
 	if (ret < 0) {

---
base-commit: 09a36f3815fa2b8b490d085bd52abe1817fe9b25
change-id: 20261214-q6apm-silent-ad4b555a3551

Best regards,
-- 
Yong Zhang <zy349931@163.com>

