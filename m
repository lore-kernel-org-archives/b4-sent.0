From: Bin Kong <0x200kb@gmail.com>
Date: Sun, 27 Dec 2026 02:30:43 +0800
Subject: [PATCH v2] ASoC: qdsp6: q6routing: Serialize stream open/close
 with routing_data lifetime
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-lumia-11-q6routing-close-lock-v2-1-cac895277006@gmail.com>
X-B4-Tracking: v=1; b=H4sIANIHMGsC/42OQQ6CMBBFr2K6dgzTSCGuvIdhUYYBRgvVFoiGc
 HcBL+DyJS/v/1lFDsJRXQ6zCjxJFN+voI8HRa3tGwapVlY60Qa1zsCNnVhAhJcJfhykb4Ccjwz
 O0wNyk9ucyaR0NmptPAPX8t77t+LHcSzvTMMW3YxW4uDDZz8w4eb9uzUhIGR1olM2VYWluTadF
 Xci36liWZYvm784kdwAAAA=
X-Change-ID: 20261227-lumia-11-q6routing-close-lock-868a8ec65c46
To: Mark Brown <broonie@kernel.org>, Jaroslav Kysela <perex@perex.cz>, 
 Srinivas Kandagatla <srini@kernel.org>, Liam Girdwood <lgirdwood@gmail.com>, 
 Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Bin Kong <0x200kb@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798309843; l=5822;
 i=0x200kb@gmail.com; s=lumia-b4; h=from:subject:message-id;
 bh=+lLoBHu2PI4DhAyikLeNWxG9OOepw4QYlOzUKHgiRFM=;
 b=dz4z4oJL9BacWLyZ+dn33hUtsAg75Chng478pO5OjoqjQ3Ism/NcLywTKfeZOrZY5KECo+L+R
 kpEalSJhoMCDLbGGs0GN7OWB+fOFwnBT0PCSd0Vcf8qmg/Um5zJUj8F
X-Developer-Key: i=0x200kb@gmail.com; a=ed25519;
 pk=JxrXstI7t0Ch0PtgQy9T7B6frkqCxfLPD8H4RK9kxxU=
X-Endpoint-Received: by B4 Relay for 0x200kb@gmail.com/lumia-b4 with auth_id=1779
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

q6routing_stream_close() accesses the global routing_data pointer and
mutates session->copps[], session->copp_map, and session->fedai_id
without checking for NULL or holding routing_data->lock, allowing
concurrent open/close paths to race on the same session entry.

In addition, q6pcm_routing_remove() clears routing_data to NULL without
synchronizing with in-flight callers, after which devres frees the
msm_routing_data allocation. Because q6adm_open() and q6adm_close() can
sleep while holding routing_data->lock, an ADSP subsystem restart or
driver unbind can free routing_data underneath an active
q6routing_stream_open() or q6routing_stream_close() call, causing a
use-after-free and NULL pointer dereference.

Add a static routing_data_lock mutex to synchronize global routing_data
updates in q6pcm_routing_probe() and q6pcm_routing_remove() against
q6routing_stream_open() and q6routing_stream_close(), and hold
routing_data->lock inside q6routing_stream_close().

Tested on Nokia Lumia 1020 (MSM8960 QDSP6 audio).

Fixes: e3a33673e845 ("ASoC: qdsp6: q6routing: Add q6routing driver")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Kong <0x200kb@gmail.com>
---
Base: linux-next (next-20261221)

Tool disclosure: an AI coding assistant assisted with auditing QDSP6
routing concurrency during audio playback/teardown and drafting this
patch; verified on real MSM8960 QDSP6 hardware (Nokia Lumia 1020 RM-875)
running Linux 6.12 and rebased onto linux-next (next-20261221).
---
Changes in v2:
- Add a static routing_data_lock mutex guarding the global routing_data
  pointer across q6pcm_routing_probe(), q6pcm_routing_remove(),
  q6routing_stream_open(), and q6routing_stream_close(), preventing
  concurrent driver unbind / ADSP SSR from clearing and freeing
  routing_data while q6adm_open() or q6adm_close() is sleeping.
- Clear routing_data under routing_data_lock if component registration
  fails in q6pcm_routing_probe().
- Link to v1: https://patch.msgid.link/20261227-lumia-11-q6routing-close-lock-v1-1-7f025e6dd1b6@gmail.com
---
 sound/soc/qcom/qdsp6/q6routing.c | 48 +++++++++++++++++++++++++++++++++-------
 1 file changed, 40 insertions(+), 8 deletions(-)

diff --git a/sound/soc/qcom/qdsp6/q6routing.c b/sound/soc/qcom/qdsp6/q6routing.c
index 5e532b833..51ac187ce 100644
--- a/sound/soc/qcom/qdsp6/q6routing.c
+++ b/sound/soc/qcom/qdsp6/q6routing.c
@@ -378,6 +378,7 @@ struct msm_routing_data {
 	struct mutex lock;
 };
 
+static DEFINE_MUTEX(routing_data_lock);
 static struct msm_routing_data *routing_data;
 
 /**
@@ -399,7 +400,9 @@ int q6routing_stream_open(int fedai_id, int perf_mode,
 	int copp_idx;
 	struct session_data *session, *pdata;
 
+	mutex_lock(&routing_data_lock);
 	if (!routing_data) {
+		mutex_unlock(&routing_data_lock);
 		pr_err("Routing driver not yet ready\n");
 		return -EINVAL;
 	}
@@ -408,6 +411,7 @@ int q6routing_stream_open(int fedai_id, int perf_mode,
 	if (session->port_id < 0) {
 		dev_err(routing_data->dev, "Routing not setup for MultiMedia%d Session\n",
 			session->fedai_id);
+		mutex_unlock(&routing_data_lock);
 		return -EINVAL;
 	}
 
@@ -430,6 +434,7 @@ int q6routing_stream_open(int fedai_id, int perf_mode,
 
 	if (IS_ERR_OR_NULL(copp)) {
 		mutex_unlock(&routing_data->lock);
+		mutex_unlock(&routing_data_lock);
 		return -EINVAL;
 	}
 
@@ -450,6 +455,7 @@ int q6routing_stream_open(int fedai_id, int perf_mode,
 				 payload, perf_mode);
 	}
 	mutex_unlock(&routing_data->lock);
+	mutex_unlock(&routing_data_lock);
 
 	return 0;
 }
@@ -481,9 +487,19 @@ void q6routing_stream_close(int fedai_id, int stream_type)
 	struct session_data *session;
 	int idx;
 
+	mutex_lock(&routing_data_lock);
+	if (!routing_data) {
+		mutex_unlock(&routing_data_lock);
+		return;
+	}
+
+	mutex_lock(&routing_data->lock);
 	session = get_session_from_id(routing_data, fedai_id);
-	if (!session)
+	if (!session) {
+		mutex_unlock(&routing_data->lock);
+		mutex_unlock(&routing_data_lock);
 		return;
+	}
 
 	for_each_set_bit(idx, &session->copp_map, MAX_COPPS_PER_PORT) {
 		if (session->copps[idx]) {
@@ -494,6 +510,8 @@ void q6routing_stream_close(int fedai_id, int stream_type)
 
 	session->fedai_id = -1;
 	session->copp_map = 0;
+	mutex_unlock(&routing_data->lock);
+	mutex_unlock(&routing_data_lock);
 }
 EXPORT_SYMBOL_GPL(q6routing_stream_close);
 
@@ -1222,23 +1240,37 @@ static const struct snd_soc_component_driver msm_soc_routing_component = {
 static int q6pcm_routing_probe(struct platform_device *pdev)
 {
 	struct device *dev = &pdev->dev;
+	struct msm_routing_data *data;
+	int ret;
 
-	routing_data = devm_kzalloc_obj(dev, *routing_data);
-	if (!routing_data)
+	data = devm_kzalloc_obj(dev, *data);
+	if (!data)
 		return -ENOMEM;
 
-	routing_data->dev = dev;
+	data->dev = dev;
+	mutex_init(&data->lock);
+	dev_set_drvdata(dev, data);
 
-	mutex_init(&routing_data->lock);
-	dev_set_drvdata(dev, routing_data);
+	mutex_lock(&routing_data_lock);
+	routing_data = data;
+	mutex_unlock(&routing_data_lock);
+
+	ret = devm_snd_soc_register_component(dev, &msm_soc_routing_component,
+					      NULL, 0);
+	if (ret) {
+		mutex_lock(&routing_data_lock);
+		routing_data = NULL;
+		mutex_unlock(&routing_data_lock);
+	}
 
-	return devm_snd_soc_register_component(dev, &msm_soc_routing_component,
-					  NULL, 0);
+	return ret;
 }
 
 static void q6pcm_routing_remove(struct platform_device *pdev)
 {
+	mutex_lock(&routing_data_lock);
 	routing_data = NULL;
+	mutex_unlock(&routing_data_lock);
 }
 
 #ifdef CONFIG_OF

---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261227-lumia-11-q6routing-close-lock-868a8ec65c46

Best regards,
--  
Bin Kong <0x200kb@gmail.com>

