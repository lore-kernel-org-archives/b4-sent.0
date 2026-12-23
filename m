From: Weidong Wang <weidongw@illinois.edu>
Date: Wed, 23 Dec 2026 12:15:42 -0600
Subject: [PATCH net] net: davinci_emac: do not return NETDEV_TX_BUSY after
 a failed pad
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-kbug-l3935-v1-1-93078973a892@illinois.edu>
X-B4-Tracking: v=1; b=H4sIAM0PLGsC/yWMTQqDMBQGryLfugFNrD+9irhI9KlPJUqipSDe3
 VSXMzBzwJNj8vhEBxx92fNiAySvCM2gbU+C28CQscwSKZWYzN6LWZXqLUqVat3lpi1yjRCsjjr
 +3bMKljbUj/S7GanZ/huc5wUcN+ZBcwAAAA==
X-Change-ID: 20261223-kbug-l3935-934aaf7bd87a
To: Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: Siddharth Vadapalli <s-vadapalli@ti.com>, 
 Roger Quadros <rogerq@kernel.org>, linux-omap@vger.kernel.org, 
 netdev@vger.kernel.org, Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798049741; l=1584;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=MDD9t+SJy4snFTQ5atrhkFDiXDuyHYqDcdZMhedvLl0=;
 b=P3C2iPCQUmqb49nGwzoNw+cSDWPixBP/1/dIE72CzwI8MQT4mbwgJXnNKcSJiRFwvucu73MYc
 KfZe9j43u9KAy3z5rGpXwTDUfeZVT19Gc3qMegopAF2Jqq5QK/SSZ8R
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When skb_put_padto() fails it has already freed the skb, but
emac_dev_xmit() jumps to fail_tx and returns NETDEV_TX_BUSY, so the
core requeues the freed skb: a use-after-free and later a double free.
Count the drop and return NETDEV_TX_OK instead.

Found by a static analysis tool.

Fixes: 3ef0fdb2342c ("net: davinci_emac: switch to new cpdma layer")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/net/ethernet/ti/davinci_emac.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/net/ethernet/ti/davinci_emac.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/drivers/net/ethernet/ti/davinci_emac.c b/drivers/net/ethernet/ti/davinci_emac.c
index 379f2ef98b0a..f4d7e0b0f28a 100644
--- a/drivers/net/ethernet/ti/davinci_emac.c
+++ b/drivers/net/ethernet/ti/davinci_emac.c
@@ -964,7 +964,8 @@ static netdev_tx_t emac_dev_xmit(struct sk_buff *skb, struct net_device *ndev)
 	if (unlikely(ret_code < 0)) {
 		if (netif_msg_tx_err(priv) && net_ratelimit())
 			dev_err(emac_dev, "DaVinci EMAC: packet pad failed");
-		goto fail_tx;
+		ndev->stats.tx_dropped++;
+		return NETDEV_TX_OK;
 	}
 
 	skb_tx_timestamp(skb);

---
base-commit: c7e9456f54e0ca943a63b627386add955565b9fb
change-id: 20261223-kbug-l3935-934aaf7bd87a

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

