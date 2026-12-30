From: Weidong Wang <weidongw@illinois.edu>
Date: Wed, 30 Dec 2026 15:02:25 -0600
Subject: [PATCH net] net: niu: clear tx_buffs[] skb when a TX fragment
 mapping fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-kbug-l2561-v1-1-0bd7ebc79111@illinois.edu>
X-B4-Tracking: v=1; b=H4sIAGBxNWsC/yWMwQqDMBAFf0Xe2YC7jQr9leKhiauuSloSLQXx3
 5u2xxmYOZAkqiRciwNRXpr0ETJQWcBP9zCK0T4zuOKG+FKZxe2jWbluyFDf2sFZ64ktcvCMMuj
 7N7shyIbuL9PuZvHbd4Pz/ABWNeFrcwAAAA==
X-Change-ID: 20261230-kbug-l2561-1d74fb44c124
To: Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: Thomas Fourier <fourier.thomas@gmail.com>, 
 Simon Horman <horms@kernel.org>, netdev@vger.kernel.org, 
 Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798664545; l=1479;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=U8LDI1p4D8K+Iu0mdRCpdx0S17M4IPv1L6ke/fHw3Ms=;
 b=QRpK5tP4RWViMaOLbx6wxxWjn7NGXwLrbK2FI80P7aFikO/48EozrYHQ46x1pjrSPg0ktQbJ/
 /K/PfISs+myCGvdXR5zd/6ru+wrxgwLgLIiW16NT0hE67ULxjmQdFF+
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

niu_start_xmit() records the skb in rp->tx_buffs[rp->prod] before
mapping the fragments. When a fragment mapping fails, the error path
frees the skb but leaves the slot pointing at it, so a later ring
reset or teardown calls release_tx_packet() on it: a use-after-free,
double DMA unmap and double free. Clear the slot on the error path.

Found by a static analysis tool.

Fixes: 561aa0e22b70 ("nui: Fix dma_mapping_error() check")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
The fix and the changelog were drafted with AI assistance (Claude Code),
then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/net/ethernet/sun/niu.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/net/ethernet/sun/niu.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/drivers/net/ethernet/sun/niu.c b/drivers/net/ethernet/sun/niu.c
index 4c58733b51d9..c056665c95c5 100644
--- a/drivers/net/ethernet/sun/niu.c
+++ b/drivers/net/ethernet/sun/niu.c
@@ -6754,6 +6754,7 @@ static netdev_tx_t niu_start_xmit(struct sk_buff *skb,
 
 	np->ops->unmap_single(np->device, rp->tx_buffs[rp->prod].mapping,
 			      skb_headlen(skb), DMA_TO_DEVICE);
+	rp->tx_buffs[rp->prod].skb = NULL;
 
 out_drop:
 	rp->tx_errors++;

---
base-commit: 14fad56fae1997855d9dc227ba62e4c2a6b36416
change-id: 20261230-kbug-l2561-1d74fb44c124

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

