From: Yong Zhang <zy349931@163.com>
Date: Mon, 14 Dec 2026 07:57:20 +0800
Subject: [PATCH v6 2/2] ASoC: qcom: q6apm: install the callback once the
 driver data is ready
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-apr-v6-v6-2-6c5aa5104206@163.com>
References: <20261214-apr-v6-v6-0-6c5aa5104206@163.com>
In-Reply-To: <20261214-apr-v6-v6-0-6c5aa5104206@163.com>
To: broonie@kernel.org, srini@kernel.org, andersson@kernel.org
Cc: Yong Zhang <zy349931@163.com>, linux-kernel@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797206504; l=2512;
 i=zy349931@163.com; s=20261214; h=from:subject:message-id;
 bh=xYWXVzzF8xJ5JEt++Us8FWo9WiB8KzSnr/TQJvM7s68=;
 b=+u+uOJ/EL4rXJ+vMIZpgZzqGUqlGowTAyZLqju2Ho1QqbsJvWGrnt/YAUHEZbTfzozniYdlo/
 z/UgFHzScN8AoWapNSfGCKZnjlHqKD4YB4/WSOak/aBx5JEmfy4V582
X-Developer-Key: i=zy349931@163.com; a=ed25519;
 pk=hK76ZUNMQCDoS1asHLzFDYD4z4nK3TOXKcb30dSPTVI=
X-Endpoint-Received: by B4 Relay for zy349931@163.com/20261214 with auth_id=1867
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

q6apm sends APM_CMD_GET_SPF_STATE from its probe and waits for the reply.
Install the service callback once the driver data is in place, so that
the reply is handled instead of being dropped.

The callback is published with release semantics through
gpr_set_callback(), which pairs with the acquire load in the GPR receive
path.  Publish the q6apm pointer only after that, also with release
semantics, so a concurrent q6apm_is_adsp_ready() cannot observe the
driver before its callback is installed.

Fixes: 5477518b8a0e ("ASoC: qdsp6: audioreach: add q6apm support")
Signed-off-by: Yong Zhang <zy349931@163.com>
---
 sound/soc/qcom/qdsp6/q6apm.c | 24 ++++++++++++++++++++----
 1 file changed, 20 insertions(+), 4 deletions(-)

diff --git a/sound/soc/qcom/qdsp6/q6apm.c b/sound/soc/qcom/qdsp6/q6apm.c
index 4cb597d73..64b03f595 100644
--- a/sound/soc/qcom/qdsp6/q6apm.c
+++ b/sound/soc/qcom/qdsp6/q6apm.c
@@ -29,6 +29,8 @@ struct apm_graph_mgmt_cmd {
 
 static struct q6apm *g_apm;
 
+static int apm_callback(const struct gpr_resp_pkt *data, void *priv, int op);
+
 int q6apm_send_cmd_sync(struct q6apm *apm, struct gpr_pkt *pkt,
 			uint32_t rsp_opcode)
 {
@@ -156,8 +158,11 @@ static int q6apm_get_apm_state(struct q6apm *apm)
 
 bool q6apm_is_adsp_ready(void)
 {
-	if (g_apm)
-		return q6apm_get_apm_state(g_apm);
+	/* Pairs with the release store in apm_probe(). */
+	struct q6apm *apm = smp_load_acquire(&g_apm);
+
+	if (apm)
+		return q6apm_get_apm_state(apm);
 
 	return false;
 }
@@ -904,7 +909,17 @@ static int apm_probe(gpr_device_t *gdev)
 	idr_init(&apm->modules_idr);
 
 	dev_set_drvdata(dev, apm);
-	g_apm = apm;
+
+	/*
+	 * Install the callback once the driver data is in place: the state
+	 * query below is answered asynchronously and the reply is handled by
+	 * apm_callback().  Publish the driver with release semantics, so a
+	 * concurrent q6apm_is_adsp_ready() cannot observe it before the
+	 * callback is installed.
+	 */
+	gpr_set_callback(gdev, apm_callback);
+	/* Publish the driver only once its callback is installed. */
+	smp_store_release(&g_apm, apm);
 
 	q6apm_get_apm_state(apm);
 
@@ -923,7 +938,8 @@ static int apm_probe(gpr_device_t *gdev)
 
 static void apm_remove(gpr_device_t *gdev)
 {
-	g_apm = NULL;
+	/* Pairs with the acquire load in q6apm_is_adsp_ready(). */
+	smp_store_release(&g_apm, NULL);
 	of_platform_depopulate(&gdev->dev);
 	snd_soc_unregister_component(&gdev->dev);
 }

-- 
2.56.1

