From: Suyuan Wang <shyckless@gmail.com>
Date: Wed, 09 Dec 2026 11:48:13 +0000
Subject: [PATCH net] net: cpsw: don't disable NAPI on early open errors
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-cpsw-open-v1-1-f73f2d064cae@gmail.com>
X-B4-Tracking: v=1; b=H4sIAPw/GWsC/yWMwQqDMBAFf0Xe2cCaoNL+SvGg6VbXQwxZtQXx3
 5va4wzDHFBOwop7cSDxLipLyFCVBfzUh5GNPDPDkm0qSzfjo77NEjmYtnbkrCOioUHuY+KXfK7
 XA4FXdH+p2zCzX38XnOcX5mGzZnIAAAA=
X-Change-ID: 20261209-cpsw-open-7530323000b6
To: davem@davemloft.net, edumazet@kernel.org, andrew+netdev@lunn.ch, 
 kuba@kernel.org, pabeni@redhat.com
Cc: shaozhengchao@huawei.com, linux-kernel@vger.kernel.org, 
 linux-omap@vger.kernel.org, netdev@vger.kernel.org, s-vadapalli@ti.com, 
 rogerq@kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796816893; l=2116;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=skIHn40LqhlRT0k96HOoxTbKZvM7sH8uyoQd3rzvKHY=;
 b=7Vpdi0qAicnnY5oHzYx20sJ5lFcM8mg0OpREjiGqx3qjuTptzwtsA2Hohlk7IGe7fiUjOv0Ux
 MQ8dIamPMpAD8PMyL+tqkYN0p/OzJRPfescOMq0e5brsGRtXYIlIbJi
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

cpsw_ndo_open() sets the real number of TX and RX queues first. If
either call fails, it jumps to err_cleanup. When no other port is open
(cpsw->usage_count is 0), err_cleanup does:

	napi_disable(&cpsw->napi_rx);
	napi_disable(&cpsw->napi_tx);

But NAPI is only enabled further down in cpsw_ndo_open(). At this point
both NAPI instances are still disabled, so napi_disable() waits forever
for NAPI_STATE_SCHED to clear and the open hangs.

These failures happen before this open initializes the ports or enables
the shared NAPI instances. Skip the later cleanup and only release the
runtime PM reference, as cpsw_new.c already does for the same two
errors.

Found with a static analysis tool and checked by hand. I haven't hit this
on hardware; it comes from reading the code.

Fixes: 6d47b53fb3f3 ("net: cpsw: disable napi in cpsw_ndo_open()")
Cc: stable@vger.kernel.org
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
Compile tested on x86_64 (W=1). I don't have the hardware.
---
 drivers/net/ethernet/ti/cpsw.c | 5 +++--
 1 file changed, 3 insertions(+), 2 deletions(-)

diff --git a/drivers/net/ethernet/ti/cpsw.c b/drivers/net/ethernet/ti/cpsw.c
index 14350ec5b7d0..898f2b747739 100644
--- a/drivers/net/ethernet/ti/cpsw.c
+++ b/drivers/net/ethernet/ti/cpsw.c
@@ -793,13 +793,13 @@ static int cpsw_ndo_open(struct net_device *ndev)
 	ret = netif_set_real_num_tx_queues(ndev, cpsw->tx_ch_num);
 	if (ret) {
 		dev_err(priv->dev, "cannot set real number of tx queues\n");
-		goto err_cleanup;
+		goto pm_cleanup;
 	}
 
 	ret = netif_set_real_num_rx_queues(ndev, cpsw->rx_ch_num);
 	if (ret) {
 		dev_err(priv->dev, "cannot set real number of rx queues\n");
-		goto err_cleanup;
+		goto pm_cleanup;
 	}
 
 	reg = cpsw->version;
@@ -888,6 +888,7 @@ static int cpsw_ndo_open(struct net_device *ndev)
 	}
 
 	for_each_slave(priv, cpsw_slave_stop, cpsw);
+pm_cleanup:
 	pm_runtime_put_sync(cpsw->dev);
 	netif_carrier_off(priv->ndev);
 	return ret;



