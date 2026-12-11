From: Maksim Kukuruza <cyeteam@proton.me>
Date: Sat, 12 Dec 2026 00:31:32 +0400
Subject: [PATCH net 9/9] net: wwan: t7xx: Use wwan_netdev_drvpriv() in
 tx_timeout
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-b4-t7xx-fm350-s1-v1-9-733ff4626976@proton.me>
References: <20261212-b4-t7xx-fm350-s1-v1-0-733ff4626976@proton.me>
In-Reply-To: <20261212-b4-t7xx-fm350-s1-v1-0-733ff4626976@proton.me>
To: Chandrashekar Devegowda <chandrashekar.devegowda@intel.com>, 
 Liu Haijun <haijun.liu@mediatek.com>, 
 Ricardo Martinez <ricardo.martinez@linux.intel.com>, 
 Loic Poulain <loic.poulain@oss.qualcomm.com>, 
 Sergey Ryazanov <ryazanov.s.a@gmail.com>, 
 Johannes Berg <johannes@sipsolutions.net>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: netdev@vger.kernel.org, Maksim Kukuruza <cyeteam@proton.me>, 
 stable@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797021083; l=1788;
 i=cyeteam@proton.me; s=proton; h=from:subject:message-id;
 bh=OLCWfo/+uiGRBWQeQ31spcHz7dsg55452QK2XBA3v2w=;
 b=7BEMY+OOB9iCV/+J/ToGtQqzjg7i1yEh076tMCyHnhTrULjMoBkg/6Fhxp8odKXVvRi/26ZiE
 74glgRWkrS/BrX/LzigrIEYLlBAeR/xeb5/HUYZFnoMB7649cclCPfU
X-Developer-Key: i=cyeteam@proton.me; a=ed25519;
 pk=uUJG+WREb5BxI+5gcvuWh+gdI+boUQNjJ4NhBkL1ptI=
X-Endpoint-Received: by B4 Relay for cyeteam@proton.me/proton with auth_id=1847
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The WWAN core puts struct wwan_netdev_priv in front of the driver's
private data, and the rest of t7xx_netdev.c gets its struct t7xx_ccmni
through wwan_netdev_drvpriv(). t7xx_ccmni_tx_timeout() uses
netdev_priv() instead. On 64-bit, atomic_t usage sits at offset 4 of
struct t7xx_ccmni while drv_priv[] starts at offset 8 of struct
wwan_netdev_priv, so ccmni->usage reads the zeroed padding after link_id
and the handler never wakes the queues.

I found this by code inspection with an AI assistant, Claude. I didn't
test the timeout path itself.

Claude Opus 5.5, running in Claude Code, wrote this patch and this
message.

Tested on an ASUS VivoBook S14 M433IA (Ryzen 5 4500U) with a Fibocom
FM350-GL (14c3:4d75, subsystem 1cf8:3502, firmware 29.23.30) that is the
5G uplink of a home router. The same change has run there out of tree
since 2026-11-26. This exact patch was only build-tested on net, and no
kernel selftests cover this driver.

Fixes: 05d19bf500f8 ("net: wwan: t7xx: Add WWAN network interface")
Cc: stable@vger.kernel.org
Signed-off-by: Maksim Kukuruza <cyeteam@proton.me>
---
 drivers/net/wwan/t7xx/t7xx_netdev.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/net/wwan/t7xx/t7xx_netdev.c b/drivers/net/wwan/t7xx/t7xx_netdev.c
index a4419752c383..f050d225034e 100644
--- a/drivers/net/wwan/t7xx/t7xx_netdev.c
+++ b/drivers/net/wwan/t7xx/t7xx_netdev.c
@@ -173,7 +173,7 @@ static netdev_tx_t t7xx_ccmni_start_xmit(struct sk_buff *skb, struct net_device
 
 static void t7xx_ccmni_tx_timeout(struct net_device *dev, unsigned int __always_unused txqueue)
 {
-	struct t7xx_ccmni *ccmni = netdev_priv(dev);
+	struct t7xx_ccmni *ccmni = wwan_netdev_drvpriv(dev);
 
 	dev->stats.tx_errors++;
 

-- 
2.56.1

