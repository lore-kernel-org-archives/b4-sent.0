From: Weidong Wang <weidongw@illinois.edu>
Date: Wed, 30 Dec 2026 15:02:14 -0600
Subject: [PATCH net] forcedeth: clear the RX ring slot when the skb DMA
 mapping fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-kbug-l2411-v1-1-d779f673ae73@illinois.edu>
X-B4-Tracking: v=1; b=H4sIAFVxNWsC/yWM0Q5DQBQFf0XOs03sxSq/0vQBvbgqS3aRJuLfu
 +VxJpk54NkJe1TRAce7eJltAB1HaIfa9qzkHRiUkNGUJurTbL2aKNNa5Q82qSkpy4sSIVgcd/K
 9Zk9YXvG6pd+akdv1v8F5/gAWJ9SvcwAAAA==
X-Change-ID: 20261230-kbug-l2411-58e636924579
To: Rain River <rain.1986.08.12@gmail.com>, 
 Zhu Yanjun <zyjzyj2000@gmail.com>
Cc: Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 netdev@vger.kernel.org, Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798664534; l=1894;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=OdjGs0ovBFj8t0opI7cst20oCkkIvB+mO6u3AHDz/zE=;
 b=wZKYuR4mOPmsO/8/si/cvQS9u6rEea+sxX97jgpZ++F+YD2NrCXHqQ6Ama+4xceRtB4W3fr5i
 zo8fcK52LGgCfSODbIomHqmf6aNvxk7ZgTc2IBCzU535sPi1GNLAA4X
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

nv_alloc_rx() and nv_alloc_rx_optimized() store the new skb in
np->put_rx_ctx->skb before mapping it, and free it on a mapping error
without clearing the slot. If nv_drain_rx() runs before a later refill
overwrites the slot, it unmaps and frees the already freed skb again.
Clear the slot after freeing the skb.

Found by a static analysis tool.

Fixes: 612a7c4e73f3 ("forcedeth: Fix WARNINGS that result when DMA mapping is not checked")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
The fix and the changelog were drafted with AI assistance (Claude Code),
then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/net/ethernet/nvidia/forcedeth.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/net/ethernet/nvidia/forcedeth.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/drivers/net/ethernet/nvidia/forcedeth.c b/drivers/net/ethernet/nvidia/forcedeth.c
index e8e2aa34ddc4..462de8396738 100644
--- a/drivers/net/ethernet/nvidia/forcedeth.c
+++ b/drivers/net/ethernet/nvidia/forcedeth.c
@@ -1825,6 +1825,7 @@ static int nv_alloc_rx(struct net_device *dev)
 			if (unlikely(dma_mapping_error(&np->pci_dev->dev,
 						       np->put_rx_ctx->dma))) {
 				kfree_skb(skb);
+				np->put_rx_ctx->skb = NULL;
 				goto packet_dropped;
 			}
 			np->put_rx_ctx->dma_len = skb_tailroom(skb);
@@ -1866,6 +1867,7 @@ static int nv_alloc_rx_optimized(struct net_device *dev)
 			if (unlikely(dma_mapping_error(&np->pci_dev->dev,
 						       np->put_rx_ctx->dma))) {
 				kfree_skb(skb);
+				np->put_rx_ctx->skb = NULL;
 				goto packet_dropped;
 			}
 			np->put_rx_ctx->dma_len = skb_tailroom(skb);

---
base-commit: 14fad56fae1997855d9dc227ba62e4c2a6b36416
change-id: 20261230-kbug-l2411-58e636924579

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

