From: Yong Zhang <zy349931@163.com>
Date: Mon, 14 Dec 2026 09:21:15 +0800
Subject: [PATCH v4] ASoC: qcom: q6apm: don't log an expected SPF state
 timeout
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-q6apm-silent-v4-1-c546a2390049@163.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/3XMSwrCMBAA0KuEWTdivpSuvId0kc9oB2zTJiUoJ
 XcXu3f7Fu+AgpmwwMAOyFipUFpgYLpjECa3PJFThIGBvEorpNB8s26deaEXLjt3UXtjjFPGCOg
 YrBkf9D67+9gxmKjsKX/Ovaqf/omq4oJ77KMJzntv+5uw6hLSDGNr7QtovkUupgAAAA==
X-Change-ID: 20261214-q6apm-silent-ad4b555a3551
To: andersson@kernel.org, broonie@kernel.org, srini@kernel.org
Cc: linux-kernel@vger.kernel.org, Yong Zhang <zy349931@163.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797211275; l=7043;
 i=zy349931@163.com; s=20261214; h=from:subject:message-id;
 bh=xXLFrDiu7FnGbhRM/2sAD9WqeTFEgWuGT84VcdC04fc=;
 b=+s3wB3bcOtov5m4epKyzhpzZ+ah/OyngS/1yjSab7JL+OmmgCBct7hVSx6igmXhfkUs8aW0HM
 GsWg5hsyWo6AHrNMJdDtR/SJxrxzqV3t1/Lcg047/0frIhTDEVlIhJ3
X-Developer-Key: i=zy349931@163.com; a=ed25519;
 pk=hK76ZUNMQCDoS1asHLzFDYD4z4nK3TOXKcb30dSPTVI=
X-Endpoint-Received: by B4 Relay for zy349931@163.com/20261214 with auth_id=1867
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

APM_CMD_GET_SPF_STATE is also used as a DSP readiness check.  apm_probe()
sends it before the DSP has finished booting, and q6apm_is_adsp_ready()
sends it again when q6prm probes.  A timeout during the boot-time check is
expected and not actionable, but it is logged as an error on every boot:

  qcom-apm gprsvc:service:2:1: CMD timeout for [1001021] opcode

Add audioreach_send_cmd_sync_common() with a flag that logs the timeout at
debug level, and use it only for the query in apm_probe().  The query from
q6apm_is_adsp_ready() keeps logging timeouts as errors, so real post-probe
DSP failures are still reported.

The five second wait is kept; a delay before the query was tried and did
not help.  The dropped reply that the callback ordering used to cause is
fixed by "soc: qcom: apr: let drivers install their callback when ready";
this change only avoids the noisy log for the boot-time check.

Tested on the Xiaomi Pad 6S Pro (sm8550): the message is gone and audio
playback and capture still work.

Signed-off-by: Yong Zhang <zy349931@163.com>
---
Changes in v4:
- EDITME: describe what is new in this series revision.
- EDITME: use bulletpoints and terse descriptions.
- Link to v3: https://lore.kernel.org/r/20261214-q6apm-silent-v3-1-be8d5cabbb68@163.com
---
 sound/soc/qcom/qdsp6/audioreach.c | 23 ++++++++++++++++++-----
 sound/soc/qcom/qdsp6/audioreach.h |  6 ++++++
 sound/soc/qcom/qdsp6/q6apm.c      | 27 +++++++++++++++++++--------
 3 files changed, 43 insertions(+), 13 deletions(-)

diff --git a/sound/soc/qcom/qdsp6/audioreach.c b/sound/soc/qcom/qdsp6/audioreach.c
index b682a6a7e..078adef7f 100644
--- a/sound/soc/qcom/qdsp6/audioreach.c
+++ b/sound/soc/qcom/qdsp6/audioreach.c
@@ -590,10 +590,12 @@ void *audioreach_alloc_graph_pkt(struct q6apm *apm,
 }
 EXPORT_SYMBOL_GPL(audioreach_alloc_graph_pkt);
 
-int audioreach_send_cmd_sync(struct device *dev, gpr_device_t *gdev,
-			     struct gpr_ibasic_rsp_result_t *result, struct mutex *cmd_lock,
-			     gpr_port_t *port, wait_queue_head_t *cmd_wait,
-			     struct gpr_pkt *pkt, uint32_t rsp_opcode)
+int audioreach_send_cmd_sync_common(struct device *dev, gpr_device_t *gdev,
+					   struct gpr_ibasic_rsp_result_t *result,
+					   struct mutex *cmd_lock, gpr_port_t *port,
+					   wait_queue_head_t *cmd_wait,
+					   struct gpr_pkt *pkt, uint32_t rsp_opcode,
+					   bool silent_timeout)
 {
 
 	struct gpr_hdr *hdr = &pkt->hdr;
@@ -620,7 +622,10 @@ int audioreach_send_cmd_sync(struct device *dev, gpr_device_t *gdev,
 		rc = wait_event_timeout(*cmd_wait, (result->opcode == hdr->opcode), 5 * HZ);
 
 	if (!rc) {
-		dev_err(dev, "CMD timeout for [%x] opcode\n", hdr->opcode);
+		if (silent_timeout)
+			dev_dbg(dev, "CMD timeout for [%x] opcode\n", hdr->opcode);
+		else
+			dev_err(dev, "CMD timeout for [%x] opcode\n", hdr->opcode);
 		rc = -ETIMEDOUT;
 	} else if (result->status > 0) {
 		dev_err(dev, "DSP returned error[%x] %x\n", hdr->opcode, result->status);
@@ -634,6 +639,14 @@ int audioreach_send_cmd_sync(struct device *dev, gpr_device_t *gdev,
 	mutex_unlock(cmd_lock);
 	return rc;
 }
+int audioreach_send_cmd_sync(struct device *dev, gpr_device_t *gdev,
+			     struct gpr_ibasic_rsp_result_t *result, struct mutex *cmd_lock,
+			     gpr_port_t *port, wait_queue_head_t *cmd_wait,
+			     struct gpr_pkt *pkt, uint32_t rsp_opcode)
+{
+	return audioreach_send_cmd_sync_common(dev, gdev, result, cmd_lock, port,
+					       cmd_wait, pkt, rsp_opcode, false);
+}
 EXPORT_SYMBOL_GPL(audioreach_send_cmd_sync);
 
 int audioreach_graph_send_cmd_sync(struct q6apm_graph *graph, struct gpr_pkt *pkt,
diff --git a/sound/soc/qcom/qdsp6/audioreach.h b/sound/soc/qcom/qdsp6/audioreach.h
index 587f14ce7..fac562f43 100644
--- a/sound/soc/qcom/qdsp6/audioreach.h
+++ b/sound/soc/qcom/qdsp6/audioreach.h
@@ -1030,6 +1030,12 @@ int audioreach_send_cmd_sync(struct device *dev, gpr_device_t *gdev,
 			     struct mutex *cmd_lock, gpr_port_t *port,
 			     wait_queue_head_t *cmd_wait,
 			     struct gpr_pkt *pkt, uint32_t rsp_opcode);
+int audioreach_send_cmd_sync_common(struct device *dev, gpr_device_t *gdev,
+				    struct gpr_ibasic_rsp_result_t *result,
+				    struct mutex *cmd_lock, gpr_port_t *port,
+				    wait_queue_head_t *cmd_wait,
+				    struct gpr_pkt *pkt, uint32_t rsp_opcode,
+				    bool silent_timeout);
 int audioreach_graph_send_cmd_sync(struct q6apm_graph *graph,
 				   struct gpr_pkt *pkt,
 				   uint32_t rsp_opcode);
diff --git a/sound/soc/qcom/qdsp6/q6apm.c b/sound/soc/qcom/qdsp6/q6apm.c
index 4cb597d73..bdd628512 100644
--- a/sound/soc/qcom/qdsp6/q6apm.c
+++ b/sound/soc/qcom/qdsp6/q6apm.c
@@ -29,15 +29,22 @@ struct apm_graph_mgmt_cmd {
 
 static struct q6apm *g_apm;
 
-int q6apm_send_cmd_sync(struct q6apm *apm, struct gpr_pkt *pkt,
-			uint32_t rsp_opcode)
+static int q6apm_send_cmd_sync_common(struct q6apm *apm, struct gpr_pkt *pkt,
+				      uint32_t rsp_opcode, bool may_timeout)
 {
 	gpr_device_t *gdev = apm->gdev;
 
 	pkt->hdr.dest_domain = audioreach_gpr_dest_domain(gdev);
 
-	return audioreach_send_cmd_sync(&gdev->dev, gdev, &apm->result, &apm->lock,
-					NULL, &apm->wait, pkt, rsp_opcode);
+	return audioreach_send_cmd_sync_common(&gdev->dev, gdev, &apm->result,
+					      &apm->lock, NULL, &apm->wait, pkt,
+					      rsp_opcode, may_timeout);
+}
+
+int q6apm_send_cmd_sync(struct q6apm *apm, struct gpr_pkt *pkt,
+			uint32_t rsp_opcode)
+{
+	return q6apm_send_cmd_sync_common(apm, pkt, rsp_opcode, false);
 }
 
 static struct audioreach_graph *q6apm_get_audioreach_graph(struct q6apm *apm, uint32_t graph_id)
@@ -142,14 +149,18 @@ static void q6apm_put_audioreach_graph(struct kref *ref)
 }
 
 
-static int q6apm_get_apm_state(struct q6apm *apm)
+static int q6apm_get_apm_state(struct q6apm *apm, bool quiet)
 {
 	struct gpr_pkt *pkt __free(kfree) = audioreach_alloc_apm_cmd_pkt(0,
 								APM_CMD_GET_SPF_STATE, 0);
 	if (IS_ERR(pkt))
 		return PTR_ERR(pkt);
 
-	q6apm_send_cmd_sync(apm, pkt, APM_CMD_RSP_GET_SPF_STATE);
+	/*
+	 * This query also serves as a DSP readiness check, and the DSP may
+	 * still be booting when it is sent; a timeout here is expected.
+	 */
+	q6apm_send_cmd_sync_common(apm, pkt, APM_CMD_RSP_GET_SPF_STATE, quiet);
 
 	return apm->state;
 }
@@ -157,7 +168,7 @@ static int q6apm_get_apm_state(struct q6apm *apm)
 bool q6apm_is_adsp_ready(void)
 {
 	if (g_apm)
-		return q6apm_get_apm_state(g_apm);
+		return q6apm_get_apm_state(g_apm, false);
 
 	return false;
 }
@@ -906,7 +917,7 @@ static int apm_probe(gpr_device_t *gdev)
 	dev_set_drvdata(dev, apm);
 	g_apm = apm;
 
-	q6apm_get_apm_state(apm);
+	q6apm_get_apm_state(apm, true);
 
 	ret = snd_soc_register_component(dev, &q6apm_audio_component, NULL, 0);
 	if (ret < 0) {

---
base-commit: 09a36f3815fa2b8b490d085bd52abe1817fe9b25
change-id: 20261214-q6apm-silent-ad4b555a3551

Best regards,
-- 
Yong Zhang <zy349931@163.com>

