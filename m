From: Zijie Zhao <zzjas98@gmail.com>
Date: Tue, 15 Dec 2026 13:59:56 -0600
Subject: [PATCH net] net: mvpp2: cancel stats_work before freeing the port
 on remove
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-kbug-l2870-v1-1-f77cd00a4b0d@gmail.com>
X-B4-Tracking: v=1; b=H4sIADycIWsC/yWMQQqDMBQFryJv3YBJsBWvIi40/2t/lSiJloJ4d
 6NdzsDMjshBOKLKdgT+SpTZJ9CPDO7d+oGVUGKY3Dy10YUau21QkylfuXKWmLQtybaEFCyBe/n
 dsxqeVzR/Gbfuw269NjiOE7GVyi9zAAAA
X-Change-ID: 20261215-kbug-l2870-c3ded138d3ad
To: Marcin Wojtas <marcin.s.wojtas@gmail.com>, 
 Russell King <linux@armlinux.org.uk>
Cc: Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Miquel Raynal <miquel.raynal@bootlin.com>, netdev@vger.kernel.org, 
 Zijie Zhao <zzjas98@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797364800; l=2187;
 i=zzjas98@gmail.com; s=20261209; h=from:subject:message-id;
 bh=1lgSJCKVAulLL8UBAsKT/CH57Dapd6i5Q1h0oEUMLLY=;
 b=kL0EL1YEqdmtAA7FAOzXolyuiGz1QiBEwPig2qRmNJA2qdBM7sliT9IK+SYXce/Ntg4tjqLVK
 BUMk/mUsSMHCSL5spDEIxkMBvnoTtjk2e9edOC/kgYuX9wLqnn3TkAr
X-Developer-Key: i=zzjas98@gmail.com; a=ed25519;
 pk=HjBxYGLAafapgD/ZkFAPuZPQft4Em3KsG+24pbfhdm4=
X-Endpoint-Received: by B4 Relay for zzjas98@gmail.com/20261209 with auth_id=1816
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mvpp2_ethtool_get_stats() starts the self-rearming stats_work even
when the interface is down, and only mvpp2_stop() cancels it. If the
port is down when the device is removed, mvpp2_port_remove() frees the
net_device, which embeds the port and its stats_work, while the work
is still pending, leading to a use-after-free when it runs.

Cancel the work after unregister_netdev() in mvpp2_port_remove(), and
destroy gather_stats_lock only after that, once it has no users left.

Found by a static analysis tool.

Fixes: e5c500eb298a ("net: mvpp2: fix GOP statistics loop start and stop conditions")
Signed-off-by: Zijie Zhao <zzjas98@gmail.com>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/net/ethernet/marvell/mvpp2/mvpp2_main.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/net/ethernet/marvell/mvpp2/mvpp2_main.c | 6 +++---
 1 file changed, 3 insertions(+), 3 deletions(-)

diff --git a/drivers/net/ethernet/marvell/mvpp2/mvpp2_main.c b/drivers/net/ethernet/marvell/mvpp2/mvpp2_main.c
index 35adcee9aa24..d09a7f1e2660 100644
--- a/drivers/net/ethernet/marvell/mvpp2/mvpp2_main.c
+++ b/drivers/net/ethernet/marvell/mvpp2/mvpp2_main.c
@@ -7203,6 +7203,8 @@ static void mvpp2_port_remove(struct mvpp2_port *port)
 	int i;
 
 	unregister_netdev(port->dev);
+	cancel_delayed_work_sync(&port->stats_work);
+	mutex_destroy(&port->gather_stats_lock);
 	if (port->phylink)
 		phylink_destroy(port->phylink);
 	free_percpu(port->pcpu);
@@ -7830,10 +7832,8 @@ static void mvpp2_remove(struct platform_device *pdev)
 
 	mvpp2_dbgfs_cleanup(priv);
 
-	for (i = 0; i < priv->port_count; i++) {
-		mutex_destroy(&priv->port_list[i]->gather_stats_lock);
+	for (i = 0; i < priv->port_count; i++)
 		mvpp2_port_remove(priv->port_list[i]);
-	}
 
 	destroy_workqueue(priv->stats_queue);
 

---
base-commit: a6beb9999c18f98613e49465ff52132969d5f5e1
change-id: 20261215-kbug-l2870-c3ded138d3ad

Best regards,
--  
Zijie Zhao <zzjas98@gmail.com>

