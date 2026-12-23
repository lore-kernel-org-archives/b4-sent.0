From: Charlie Jenkins <charjenkins@tesla.com>
Date: Tue, 22 Dec 2026 20:47:18 -0800
Subject: [PATCH] net: stmmac: skip end-of-burst TX IC while the TX timer is
 pending
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-stmmac_burst-v1-1-c247e3500dd2@tesla.com>
X-B4-Tracking: v=1; b=H4sIAFVSK2sC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIyND3eKS3NzE5Pik0qLiEt2UVCOLJHOzNMsUc0MloJaCotS0zAqwcdG
 xEH5xaVJWanIJyAyl2loA6W5dh3AAAAA=
X-Change-ID: 20261221-stmmac_burst-de28b76f9d71
To: Maxime Chevallier <maxime.chevallier@bootlin.com>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Maxime Coquelin <mcoquelin.stm32@gmail.com>, 
 Alexandre Torgue <alexandre.torgue@foss.st.com>, 
 Sasha Levin <sashal@kernel.org>, Johan Alvarado <contact@c127.dev>, 
 =?utf-8?q?Bj=C3=B6rn_T=C3=B6pel?= <bjorn@kernel.org>
Cc: netdev@vger.kernel.org, linux-stm32@st-md-mailman.stormreply.com, 
 linux-arm-kernel@lists.infradead.org, 
 Charlie Jenkins <charjenkins@tesla.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798001254; l=3778;
 i=charjenkins@tesla.com; s=20261111; h=from:subject:message-id;
 bh=PM/qFV2uidaNdi7GyVj8d9xnfZ6K57x6p1Db4fNU288=;
 b=mWDThlkgc3h8eAVQSJy6j156cxI5uQ6E8VkZFhQkMrLgIyn0C3DZp7OfmzLWMnNbnaodK9fHX
 6Aiogqz3/q7CY0Z4jpyg2y3rEyK07NM0i+Lg7aJ0OQq7GF5nVUneouq
X-Developer-Key: i=charjenkins@tesla.com; a=ed25519;
 pk=UcHY2MxMlGrG4OWEpbHAPZ2iB7xhVAktL8U7+7y1MhU=
X-Endpoint-Received: by B4 Relay for charjenkins@tesla.com/20261111 with auth_id=1484
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit d21a374995df ("net: stmmac: raise TX completion interrupt at the end
of an xmit burst") sets the IC bit on the last frame of every xmit burst.
Traffic that is sent one frame per xmit then gets an IC on every frame and
tx-frames coalescing no longer has any effect. Without coalescing, these
extra interrupts can start starving other processes.

If the TX coalescing timer is already pending, a TX clean is guaranteed
within tx-usecs, so the end-of-burst IC is not needed. Only set it when the
timer is idle. A frame sent after an idle period will complete immediately.

Fixes: d21a374995df ("net: stmmac: raise TX completion interrupt at the end of an xmit burst")
Signed-off-by: Charlie Jenkins <charjenkins@tesla.com>
---
On my hardware with a udp/tcp mixed workload:

                               pkts/irq   pkts/ic
  Before d21a374995df           24.20      24.41
  After d21a374995df            2.22       2.11
  After this series             8.23       6.18

Before commit d21a374995df ("net: stmmac: skip end-of-burst TX IC while the
TX timer is pending"), the IC rate was close to the default tx-frames
setting of 25. After it, every burst raises its own interrupt, one for
every ~2 packets here, and one per packet for traffic that is never
batched.

This series is a middle ground. Packets sent while the TX coalescing timer
is already pending are coalesced, while a packet sent after an idle period
still raises an interrupt and completes promptly.
---
 drivers/net/ethernet/stmicro/stmmac/stmmac_main.c | 20 +++++++++++++++-----
 1 file changed, 15 insertions(+), 5 deletions(-)

diff --git a/drivers/net/ethernet/stmicro/stmmac/stmmac_main.c b/drivers/net/ethernet/stmicro/stmmac/stmmac_main.c
index 296ada1990f90..2b6c91dae3b71 100644
--- a/drivers/net/ethernet/stmicro/stmmac/stmmac_main.c
+++ b/drivers/net/ethernet/stmicro/stmmac/stmmac_main.c
@@ -3372,18 +3372,24 @@ static int stmmac_init_dma_engine(struct stmmac_priv *priv)
 	return ret;
 }
 
+static struct napi_struct *stmmac_tx_napi(struct stmmac_priv *priv,
+					  struct stmmac_tx_queue *tx_q)
+{
+	struct stmmac_channel *ch = &priv->channel[tx_q->queue_index];
+
+	return tx_q->xsk_pool ? &ch->rxtx_napi : &ch->tx_napi;
+}
+
 static void stmmac_tx_timer_arm(struct stmmac_priv *priv, u32 queue)
 {
 	struct stmmac_tx_queue *tx_q = &priv->dma_conf.tx_queue[queue];
 	u32 tx_coal_timer = priv->tx_coal_timer[queue];
-	struct stmmac_channel *ch;
 	struct napi_struct *napi;
 
 	if (!tx_coal_timer)
 		return;
 
-	ch = &priv->channel[queue];
-	napi = tx_q->xsk_pool ? &ch->rxtx_napi : &ch->tx_napi;
+	napi = stmmac_tx_napi(priv, tx_q);
 
 	/* Arm timer only if napi is not already scheduled.
 	 * Try to cancel any timer if napi is scheduled, timer will be armed
@@ -4707,7 +4713,9 @@ static netdev_tx_t stmmac_tso_xmit(struct sk_buff *skb, struct net_device *dev)
 		set_ic = true;
 	else if (!tx_coal)
 		set_ic = false;
-	else if (!netdev_xmit_more())
+	else if (!netdev_xmit_more() &&
+		 (!hrtimer_active(&tx_q->txtimer) ||
+		  napi_is_scheduled(stmmac_tx_napi(priv, tx_q))))
 		set_ic = true;
 	else if (tx_packets > tx_coal)
 		set_ic = true;
@@ -5014,7 +5022,9 @@ static netdev_tx_t stmmac_xmit(struct sk_buff *skb, struct net_device *dev)
 		set_ic = true;
 	else if (!tx_coal)
 		set_ic = false;
-	else if (!netdev_xmit_more())
+	else if (!netdev_xmit_more() &&
+		 (!hrtimer_active(&tx_q->txtimer) ||
+		  napi_is_scheduled(stmmac_tx_napi(priv, tx_q))))
 		set_ic = true;
 	else if (tx_packets > tx_coal)
 		set_ic = true;

---
base-commit: 8092f60a2062c617212ef365fc78259a89286a02
change-id: 20261221-stmmac_burst-de28b76f9d71

Best regards,
--  
Charlie Jenkins <charjenkins@tesla.com>

