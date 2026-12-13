From: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
Date: Sun, 13 Dec 2026 14:22:10 +0100
Subject: [PATCH 2/2] soc: qcom: apr: Flush RX workqueue on device removal
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-apr-gpr-callback-races-v1-2-64cd546c3a65@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797168129; l=1888;
 i=gollusciolorenzo@gmail.com; s=default; h=from:subject:message-id;
 bh=Lxefn6Q3ZAlmnQesLN3Djl9gw/GBJxluQIXGAvHIylg=;
 b=fd8Q+r2/0eoJvcBbqThCMobvSLokIs+Qo9gf/MIrzIcQjvniNhJdt2SQY6N7bNi1Yk8BP5xq7
 PZXWlvat3zIBafKaOaOIvBzQdYro9Dv9q2qQWBne3qO5bAt1KaqsZ/r
X-Developer-Key: i=gollusciolorenzo@gmail.com; a=ed25519;
 pk=vjvEHm9EM/iCs/65F4jmg3XrFaZZvYGvZQRkjy5izFE=
X-Endpoint-Received: by B4 Relay for gollusciolorenzo@gmail.com/default with auth_id=1767
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

apr_do_rx_callback() and gpr_do_rx_callback() execute on apr->rxwq, look
up the service in apr->svcs_idr under apr->svcs_lock, and drop the lock
before invoking the service callback on adev.

apr_device_remove() removes the service from apr->svcs_idr and returns
without waiting for apr->rxwq to drain. Driver core then releases devres
allocations and device_unregister() frees adev via apr_dev_release(),
allowing an in-flight RX callback to dereference freed memory:

  CPU0 (RX worker)                  CPU1 (removal)
  ----------------                  --------------
  apr/gpr_do_rx_callback()
    lock(svcs_lock)
    svc = idr_find()
    unlock(svcs_lock)
                                    apr_device_remove()
                                      adrv->remove(adev)
                                      idr_remove(&svcs_idr, svc.id)
                                    devres_release_all(&adev->dev)
                                    apr_dev_release() -> kfree(adev)
    callback(..., adev)             <- use-after-free

Call flush_workqueue(apr->rxwq) after removing the service from
apr->svcs_idr, matching gpr_free_port() and the apr_add_device() error
path.

Fixes: 6adba21eb434 ("soc: qcom: Add APR bus driver")
Cc: stable@vger.kernel.org
Signed-off-by: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
---
 drivers/soc/qcom/apr.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/drivers/soc/qcom/apr.c b/drivers/soc/qcom/apr.c
index bf3181f4d..207ea8acc 100644
--- a/drivers/soc/qcom/apr.c
+++ b/drivers/soc/qcom/apr.c
@@ -385,6 +385,7 @@ static void apr_device_remove(struct device *dev)
 	spin_lock(&apr->svcs_lock);
 	idr_remove(&apr->svcs_idr, adev->svc.id);
 	spin_unlock(&apr->svcs_lock);
+	flush_workqueue(apr->rxwq);
 }
 
 static int apr_uevent(const struct device *dev, struct kobj_uevent_env *env)

-- 
2.56.1

