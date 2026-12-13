From: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
Date: Sun, 13 Dec 2026 14:22:09 +0100
Subject: [PATCH 1/2] soc: qcom: apr: Install GPR callback before client
 probe
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-apr-gpr-callback-races-v1-1-64cd546c3a65@gmail.com>
References: <20261213-apr-gpr-callback-races-v1-0-64cd546c3a65@gmail.com>
In-Reply-To: <20261213-apr-gpr-callback-races-v1-0-64cd546c3a65@gmail.com>
To: Srinivas Kandagatla <srini@kernel.org>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>, 
 Mohit Sharma <mohit.sharma@oss.qualcomm.com>, 
 Shawn Guo <shengchao.guo@oss.qualcomm.com>, linux-sound@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Lorenzo Golluscio <gollusciolorenzo@gmail.com>, stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797168129; l=3102;
 i=gollusciolorenzo@gmail.com; s=default; h=from:subject:message-id;
 bh=VmV1k1FThpGc2lI5AXRtbtUGfSoKBfY/UQvv8fcKPV4=;
 b=pBWNT3shjA91GYhQR7f8f1DMKCL73cHNnfw3Po3tuNW62dm6BJo6GPw1diCltkymDPUaqAUHP
 15aLAxDqHcWBy+bb97p85v7QdFRbaJHeAndc761Riwr14nVQQMzgRpg
X-Developer-Key: i=gollusciolorenzo@gmail.com; a=ed25519;
 pk=vjvEHm9EM/iCs/65F4jmg3XrFaZZvYGvZQRkjy5izFE=
X-Endpoint-Received: by B4 Relay for gollusciolorenzo@gmail.com/default with auth_id=1767
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

apr_device_probe() currently sets adev->svc.callback only after
adrv->probe() returns. A GPR client driver can send synchronous commands
during probe: for example, q6apm queries the SPF state via
q6apm_get_apm_state() and populates child devices that map shared memory
before apm_probe() completes. Responses arriving before probe returns
find svc->callback unset and are silently dropped, causing 5-second
command timeouts.

Install adev->svc.callback under apr->svcs_lock before calling
adrv->probe(), and snapshot svc->callback and svc->priv under
gpr->svcs_lock in gpr_do_rx_callback(). Legacy APR drivers leave
adrv->gpr_callback NULL, so no router-type check is needed.

Both GPR client callbacks (apm_callback() and prm_callback()) already
ignore packets while drvdata is NULL. If adrv->probe() fails after
setting drvdata (such as prm_probe() returning -EPROBE_DEFER), clear
adev->svc.callback under apr->svcs_lock and flush apr->rxwq so any
in-flight RX callback finishes before driver core unwinds devres
allocations.

Fixes: ec1471a898cc ("soc: qcom: apr: Add GPR support")
Cc: stable@vger.kernel.org
Signed-off-by: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
---
 drivers/soc/qcom/apr.c | 26 ++++++++++++++++++++------
 1 file changed, 20 insertions(+), 6 deletions(-)

diff --git a/drivers/soc/qcom/apr.c b/drivers/soc/qcom/apr.c
index 55f9b6a4b..bf3181f4d 100644
--- a/drivers/soc/qcom/apr.c
+++ b/drivers/soc/qcom/apr.c
@@ -276,6 +276,8 @@ static int gpr_do_rx_callback(struct packet_router *gpr, struct apr_rx_buf *abuf
 	unsigned long flags;
 	void *buf = abuf->buf;
 	int len = abuf->len;
+	gpr_port_cb callback;
+	void *priv;
 
 	hdr = buf;
 	ver = hdr->version;
@@ -307,16 +309,18 @@ static int gpr_do_rx_callback(struct packet_router *gpr, struct apr_rx_buf *abuf
 
 	spin_lock_irqsave(&gpr->svcs_lock, flags);
 	svc = idr_find(&gpr->svcs_idr, hdr->dest_port);
-	spin_unlock_irqrestore(&gpr->svcs_lock, flags);
-
 	if (!svc) {
+		spin_unlock_irqrestore(&gpr->svcs_lock, flags);
 		dev_err(gpr->dev, "GPR: Port(%x) is not registered\n",
 			hdr->dest_port);
 		return -EINVAL;
 	}
+	callback = svc->callback;
+	priv = svc->priv;
+	spin_unlock_irqrestore(&gpr->svcs_lock, flags);
 
-	if (svc->callback)
-		svc->callback(&resp, svc->priv, 0);
+	if (callback)
+		callback(&resp, priv, 0);
 
 	return 0;
 }
@@ -351,11 +355,21 @@ static int apr_device_probe(struct device *dev)
 {
 	struct apr_device *adev = to_apr_device(dev);
 	struct apr_driver *adrv = to_apr_driver(dev->driver);
+	struct packet_router *apr = adev->svc.pr;
+	unsigned long flags;
 	int ret;
 
+	spin_lock_irqsave(&apr->svcs_lock, flags);
+	adev->svc.callback = adrv->gpr_callback;
+	spin_unlock_irqrestore(&apr->svcs_lock, flags);
+
 	ret = adrv->probe(adev);
-	if (!ret)
-		adev->svc.callback = adrv->gpr_callback;
+	if (ret) {
+		spin_lock_irqsave(&apr->svcs_lock, flags);
+		adev->svc.callback = NULL;
+		spin_unlock_irqrestore(&apr->svcs_lock, flags);
+		flush_workqueue(apr->rxwq);
+	}
 
 	return ret;
 }

-- 
2.56.1

