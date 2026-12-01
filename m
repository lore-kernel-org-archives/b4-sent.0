From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 23:13:01 +0400
Subject: [PATCH net 2/3] xirc2ps_cs: free the net device when
 xirc2ps_config() fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-net2-v1-2-53345764a1dc@mbzuai.ac.ae>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796152382; l=1616;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=RtsypteCnsJg1664KfPSUPagX/zc7u0ruTAjG3ZMrHY=;
 b=1PhVt6AM4A0FDKBKdXiikXj9HAt6sUuyUQ6cmHzEGAFBOlgu+U9n9JcgXuQ7OE5WIfN8xmz3a
 Lq/StT0m8nfDBQ5B/qu0K3Do+wj6nJyQ36ZcTgWEEyMf9QRcnsjQsdl
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

xirc2ps_probe() allocates the net device with alloc_etherdev() and
returns the result of xirc2ps_config(). When xirc2ps_config() fails,
the net device is never freed. xirc2ps_detach() is the only caller of
free_netdev() and the PCMCIA core does not call the remove callback
after a failed probe.

Free the net device in xirc2ps_probe() when xirc2ps_config() returns
an error. The interrupt that was requested with the net device as
dev_id is already gone at that point, because the config_error path
calls xirc2ps_release() and pcmcia_disable_device() frees it.

Fixes: 15b99ac17295 ("[PATCH] pcmcia: add return value to _config() functions")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
 drivers/net/ethernet/xircom/xirc2ps_cs.c | 7 ++++++-
 1 file changed, 6 insertions(+), 1 deletion(-)

diff --git a/drivers/net/ethernet/xircom/xirc2ps_cs.c b/drivers/net/ethernet/xircom/xirc2ps_cs.c
index 97e88886253f..4e57b7657d94 100644
--- a/drivers/net/ethernet/xircom/xirc2ps_cs.c
+++ b/drivers/net/ethernet/xircom/xirc2ps_cs.c
@@ -475,6 +475,7 @@ xirc2ps_probe(struct pcmcia_device *link)
 {
     struct net_device *dev;
     struct local_info *local;
+    int err;
 
     dev_dbg(&link->dev, "attach()\n");
 
@@ -496,7 +497,11 @@ xirc2ps_probe(struct pcmcia_device *link)
     dev->watchdog_timeo = TX_TIMEOUT;
     INIT_WORK(&local->tx_timeout_task, xirc2ps_tx_timeout_task);
 
-    return xirc2ps_config(link);
+    err = xirc2ps_config(link);
+    if (err)
+	free_netdev(dev);
+
+    return err;
 } /* xirc2ps_attach */
 
 static void

-- 
Git-157)

