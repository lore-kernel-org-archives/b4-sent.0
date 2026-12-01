From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 23:13:02 +0400
Subject: [PATCH net 3/3] net: ftmac100: release the memory region with
 release_mem_region()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-net2-v1-3-53345764a1dc@mbzuai.ac.ae>
References: <20261201-s2p-net2-v1-0-53345764a1dc@mbzuai.ac.ae>
In-Reply-To: <20261201-s2p-net2-v1-0-53345764a1dc@mbzuai.ac.ae>
To: Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Chris Zankel <chris@zankel.net>, 
 Dominik Brodowski <linux@dominikbrodowski.net>, 
 Po-Yu Chuang <ratbert.chuang@gmail.com>
Cc: netdev@vger.kernel.org, Max Filippov <jcmvbkbc@gmail.com>, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796152382; l=1555;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=FeAeraYRJ5CSpzt/pXt8uX+tPLkxNjalRrfGetsqsKE=;
 b=UZkq3NJ7jlfd1XMaWBJ2/MtJUsEvwFNjmRDQy5zkKNMPIf4oWKqENL61KXd4DTN5iQrW8e8nf
 EafcG6ZjSE8BxVRfg8jhVTi2Xy7vYYIX8JHq6/KOkwAJKnapVeC4Trz
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ftmac100_probe() reserves the register area with request_mem_region(),
which allocates the struct resource it returns. The probe error path
and ftmac100_remove() hand that pointer to release_resource(), which
only unlinks the resource from the tree and does not free it. The
struct resource is leaked on every unbind and on every probe that
fails after the region was reserved.

Use release_mem_region(), which removes the region and frees the
struct resource.

Fixes: 8d77c036b57c ("net: add Faraday FTMAC100 10/100 Ethernet driver")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
 drivers/net/ethernet/faraday/ftmac100.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/drivers/net/ethernet/faraday/ftmac100.c b/drivers/net/ethernet/faraday/ftmac100.c
index 40ba001d4b3f..1c23029d9e17 100644
--- a/drivers/net/ethernet/faraday/ftmac100.c
+++ b/drivers/net/ethernet/faraday/ftmac100.c
@@ -1209,7 +1209,7 @@ static int ftmac100_probe(struct platform_device *pdev)
 err_register_netdev:
 	iounmap(priv->base);
 err_ioremap:
-	release_resource(priv->res);
+	release_mem_region(res->start, resource_size(res));
 err_req_mem:
 	netif_napi_del(&priv->napi);
 defer_get_mac:
@@ -1229,7 +1229,7 @@ static void ftmac100_remove(struct platform_device *pdev)
 	unregister_netdev(netdev);
 
 	iounmap(priv->base);
-	release_resource(priv->res);
+	release_mem_region(priv->res->start, resource_size(priv->res));
 
 	netif_napi_del(&priv->napi);
 	free_netdev(netdev);

-- 
Git-157)

