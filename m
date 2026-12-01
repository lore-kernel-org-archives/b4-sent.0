From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 23:13:40 +0400
Subject: [PATCH net 4/5] net: ll_temac: fix rx_skb leak in
 temac_dma_bd_init()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-lpr-net-v1-4-6d9279b0f3f1@mbzuai.ac.ae>
References: <20261201-s2p-lpr-net-v1-0-6d9279b0f3f1@mbzuai.ac.ae>
In-Reply-To: <20261201-s2p-lpr-net-v1-0-6d9279b0f3f1@mbzuai.ac.ae>
To: Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Michal Simek <michal.simek@amd.com>, Esben Haabendal <esben@geanix.com>, 
 David Heidelberg <david@ixit.cz>, Jialu Xu <xujialu@vimux.org>, 
 Linus Walleij <linusw@kernel.org>, 
 Bartosz Golaszewski <bartosz.golaszewski@oss.qualcomm.com>, 
 Byungho An <bh74.an@samsung.com>, 
 =?utf-8?q?Niklas_S=C3=B6derlund?= <niklas.soderlund@ragnatech.se>
Cc: =?utf-8?q?Niklas_S=C3=B6derlund?= <niklas.soderlund+renesas@ragnatech.se>, 
 Andrew Lunn <andrew@lunn.ch>, netdev@vger.kernel.org, 
 linux-renesas-soc@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 oe-linux-nfc@lists.linux.dev, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796152419; l=1871;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=CGpG72bzkVc4Mmt6f+BhsAqEQ6yiANXaaAdiQWg7KgM=;
 b=q3U+y4FH/VoDhTCo1ioN8WO7zVpQHQV+SCewWZGQUfjUZ9VWOqRFn5UqRZgQf6xkuus944FKs
 KOMFcev1dW1DvHc6PmX/pka5wpQTfhid3ZHWM0YJs8SBHFIfALZnmlA
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

temac_dma_bd_init() runs on every ndo_open and allocates the rx_skb
array with devm on the net device. temac_dma_bd_release() does not
free it, so every open leaves one array allocated until the device is
removed.

Allocate the array once in temac_probe(), sized for RX_BD_NUM_MAX, the
largest ring that set_ringparam accepts, and clear the entries in use
in temac_dma_bd_init(). temac_dma_bd_release() stops at the first NULL
entry, so stale pointers from the previous open must not remain.

Fixes: a63625d2a0e7 ("net: ll_temac: Fix and simplify error handling by using devres functions")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
 drivers/net/ethernet/xilinx/ll_temac_main.c | 8 +++++---
 1 file changed, 5 insertions(+), 3 deletions(-)

diff --git a/drivers/net/ethernet/xilinx/ll_temac_main.c b/drivers/net/ethernet/xilinx/ll_temac_main.c
index 45d16464c2e8..2ce4f8e944df 100644
--- a/drivers/net/ethernet/xilinx/ll_temac_main.c
+++ b/drivers/net/ethernet/xilinx/ll_temac_main.c
@@ -329,9 +329,7 @@ static int temac_dma_bd_init(struct net_device *ndev)
 	dma_addr_t skb_dma_addr;
 	int i;
 
-	lp->rx_skb = devm_kzalloc_objs(&ndev->dev, *lp->rx_skb, lp->rx_bd_num);
-	if (!lp->rx_skb)
-		goto out;
+	memset(lp->rx_skb, 0, sizeof(*lp->rx_skb) * lp->rx_bd_num);
 
 	/* allocate the tx and rx ring buffer descriptors. */
 	/* returns a virtual address and a physical address. */
@@ -1424,6 +1422,10 @@ static int temac_probe(struct platform_device *pdev)
 	spin_lock_init(&lp->rx_lock);
 	INIT_DELAYED_WORK(&lp->restart_work, ll_temac_restart_work_func);
 
+	lp->rx_skb = devm_kzalloc_objs(&pdev->dev, *lp->rx_skb, RX_BD_NUM_MAX);
+	if (!lp->rx_skb)
+		return -ENOMEM;
+
 	/* Setup mutex for synchronization of indirect register access */
 	if (pdata) {
 		if (!pdata->indirect_lock) {

-- 
Git-157)

