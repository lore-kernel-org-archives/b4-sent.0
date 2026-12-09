From: Devon Openheim <devopenm@proton.me>
Date: Wed, 09 Dec 2026 16:14:05 +0100
Subject: [PATCH] ASoC: dapm: only warn on widget overwrite when falling
 back
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-soc-dapm-overwritten-warn-v1-1-964b9e4b0aca@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQrCMBBG4auUWTuQRBD0KuIimf7qCCZlEluh9
 O5GXX6L91aqMEWl07CSYdaqJXf43UByj/kG1rGbggsHH9yRaxEe4/TkMsMW09aQeYmWWcQjpOT
 cHkK9nwxXff/e58vf9ZUekPYd0rZ9AAjgd9x9AAAA
X-Change-ID: 20261209-soc-dapm-overwritten-warn-cc1e2bb003ec
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796829245; l=2792;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=GMHvoilO/UoRuNsfp9HA9oEJ6f6UIn09qNMLHWXHNr8=;
 b=AKu/QV2HUdub9jevCyIoeSN1vklakCr+emyNUardz20OeRJPx7eKBLYD/9UHoXR582VIUxZmX
 Sb5rbPrh8lgAwoXoV2b6wlM6izzhHOCrlp0pabecAVpSn16iOvIxUfK
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

snd_soc_dapm_add_route() searches all card widgets, preferring a
widget in the current dapm context (wsink/wsource) and keeping a
tentative match from another context (wtsink/wtsource) only as a
fallback.

Previously, sink_ref and source_ref were incremented on every name
match, including when a local-context widget superseded a tentative
foreign match, and only skipped if the other endpoint had already
been found and hit break. This produced order-dependent
false-positive "ASoC: sink/source widget ... overwritten" warnings
whenever two components legitimately shared widget names (for
example PDM_RX1 and ADC1 across msm8916-wcd-analog and
msm8916-wcd-digital).

Only track wtsink/wtsource and their reference counts for non-local
DAPM contexts, and emit the overwrite warning after the loop only
when no local-context match is found and the fallback widget was
overwritten (sink_ref > 1 / source_ref > 1).

Fixes: 411db2ab7df3 ("ASoC: dapm: Add warnings for widget overwrite when adding route")
Signed-off-by: Devon Openheim <devopenm@proton.me>
---
 sound/soc/soc-dapm.c | 30 ++++++++++++++++--------------
 1 file changed, 16 insertions(+), 14 deletions(-)

diff --git a/sound/soc/soc-dapm.c b/sound/soc/soc-dapm.c
index ce2e92d4d..bb6b3655e 100644
--- a/sound/soc/soc-dapm.c
+++ b/sound/soc/soc-dapm.c
@@ -3169,38 +3169,40 @@ static int snd_soc_dapm_add_route(struct snd_soc_dapm_context *dapm,
 	 */
 	for_each_card_widgets(dapm->card, w) {
 		if (!wsink && !(strcmp(w->name, sink))) {
-			wtsink = w;
 			if (w->dapm == dapm) {
 				wsink = w;
 				if (wsource)
 					break;
+			} else {
+				wtsink = w;
+				sink_ref++;
 			}
-			sink_ref++;
-			if (sink_ref > 1)
-				dev_warn(dev,
-					"ASoC: sink widget %s overwritten\n",
-					w->name);
 			continue;
 		}
 		if (!wsource && !(strcmp(w->name, source))) {
-			wtsource = w;
 			if (w->dapm == dapm) {
 				wsource = w;
 				if (wsink)
 					break;
+			} else {
+				wtsource = w;
+				source_ref++;
 			}
-			source_ref++;
-			if (source_ref > 1)
-				dev_warn(dev,
-					"ASoC: source widget %s overwritten\n",
-					w->name);
 		}
 	}
 	/* use widget from another DAPM context if not found from this */
-	if (!wsink)
+	if (!wsink) {
+		if (sink_ref > 1)
+			dev_warn(dev, "ASoC: sink widget %s overwritten\n",
+				 wtsink->name);
 		wsink = wtsink;
-	if (!wsource)
+	}
+	if (!wsource) {
+		if (source_ref > 1)
+			dev_warn(dev, "ASoC: source widget %s overwritten\n",
+				 wtsource->name);
 		wsource = wtsource;
+	}
 
 	ret = -ENODEV;
 	if (!wsource)

---
base-commit: 36727e33dc6a7655d52370afb22696a0b418d70c
change-id: 20261209-soc-dapm-overwritten-warn-cc1e2bb003ec

Best regards,
--  
Devon Openheim <devopenm@proton.me>

