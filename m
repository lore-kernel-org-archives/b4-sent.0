From: Zijie Zhao <zzjas98@gmail.com>
Date: Wed, 16 Dec 2026 14:03:30 -0600
Subject: [PATCH net v2] net: mvpp2: don't arm stats_work from ethtool
 get_stats on a down port
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-kbug-l2870-v2-1-6b497121cb77@gmail.com>
X-B4-Tracking: v=1; b=H4sIAJHuImsC/22NzQ6CMBCEX4Xs2Zr+qBBPvofhULoLrAI1LRAN4
 d0tePU4k2++WSBSYIpwzRYINHNkP6SgDxm41g4NCcaUQUt9UVqdxbOaGtHpIpfCGSRUpkBjEdL
 gFajm9y67w0AjlL8yTtWD3LhpNqzlOPrw2S9ntcP/7LMSStR57lBKe6ok3precnd0vodyXdcv2
 56XO7sAAAA=
X-Change-ID: 20261215-kbug-l2870-c3ded138d3ad
To: Marcin Wojtas <marcin.s.wojtas@gmail.com>, 
 Russell King <linux@armlinux.org.uk>
Cc: Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Miquel Raynal <miquel.raynal@bootlin.com>, netdev@vger.kernel.org, 
 Zijie Zhao <zzjas98@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797451410; l=2461;
 i=zzjas98@gmail.com; s=20261209; h=from:subject:message-id;
 bh=cD25ngOxA+o+BCDNBtWXTcmPkCrG7TkZxk24v+cswUk=;
 b=QqcmBdgTjlOMChl5dbp6jieouIa2TWLnfw4NA7NXAa+YgBSSzaQlT6TrL/w7AxHYl6wFqnWgy
 4uhOO/Nil5dA/H8byQMK2/STSYpPIG0b5XKbGICftccGUm908/0obqs
X-Developer-Key: i=zzjas98@gmail.com; a=ed25519;
 pk=HjBxYGLAafapgD/ZkFAPuZPQft4Em3KsG+24pbfhdm4=
X-Endpoint-Received: by B4 Relay for zzjas98@gmail.com/20261209 with auth_id=1816
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mvpp2_ethtool_get_stats() goes through mvpp2_gather_hw_statistics(),
which re-arms the self-rearming stats_work, even when the interface is
down. Only mvpp2_stop() cancels the work, so it keeps polling the
counters every second, and removing the device frees the port with the
work still pending, leading to a use-after-free.

Only re-arm the work when the interface is running; otherwise just
read the counters under gather_stats_lock.

Found by a static analysis tool.

Fixes: e5c500eb298a ("net: mvpp2: fix GOP statistics loop start and stop conditions")
Suggested-by: Miquel Raynal <miquel.raynal@bootlin.com>
Signed-off-by: Zijie Zhao <zzjas98@gmail.com>
---
Changes in v2:
- Fix the root cause in mvpp2_ethtool_get_stats() instead of cancelling the work on remove (Miquel Raynal)
- v1: https://lore.kernel.org/all/20261215-kbug-l2870-v1-1-f77cd00a4b0d@gmail.com/

The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/net/ethernet/marvell/mvpp2/mvpp2_main.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/net/ethernet/marvell/mvpp2/mvpp2_main.c | 10 +++++++++-
 1 file changed, 9 insertions(+), 1 deletion(-)

diff --git a/drivers/net/ethernet/marvell/mvpp2/mvpp2_main.c b/drivers/net/ethernet/marvell/mvpp2/mvpp2_main.c
index 35adcee9aa24..c1cc9cc886ce 100644
--- a/drivers/net/ethernet/marvell/mvpp2/mvpp2_main.c
+++ b/drivers/net/ethernet/marvell/mvpp2/mvpp2_main.c
@@ -2142,8 +2142,16 @@ static void mvpp2_ethtool_get_stats(struct net_device *dev,
 
 	/* Update statistics for the given port, then take the lock to avoid
 	 * concurrent accesses on the ethtool_stats structure during its copy.
+	 * Only re-arm the statistics work while the port is up: nothing
+	 * cancels it once the port is down.
 	 */
-	mvpp2_gather_hw_statistics(&port->stats_work.work);
+	if (netif_running(dev)) {
+		mvpp2_gather_hw_statistics(&port->stats_work.work);
+	} else {
+		mutex_lock(&port->gather_stats_lock);
+		mvpp2_read_stats(port);
+		mutex_unlock(&port->gather_stats_lock);
+	}
 
 	mutex_lock(&port->gather_stats_lock);
 	memcpy(data, port->ethtool_stats,

---
base-commit: a6beb9999c18f98613e49465ff52132969d5f5e1
change-id: 20261215-kbug-l2870-c3ded138d3ad

Best regards,
--  
Zijie Zhao <zzjas98@gmail.com>

