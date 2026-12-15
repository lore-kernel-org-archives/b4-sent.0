From: Gleb Pesin <dormancygrace@gmail.com>
Date: Tue, 15 Dec 2026 13:20:57 +0000
Subject: [PATCH net] net: dsa: mt7530: refresh port isolation when joining
 a bridge
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-mt7530-isolation-v1-1-d7a116ad41fc@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMywqDMBSE4VeRWTeQRLz1VYoLNSd6ShtLTiwF8
 d2b1uV8A/8OocgkuBY7Ir1ZeA15mEuBVyTPn/93Q6CE/kTZxjtNKTOQZVqGMJNi9wOrbW2sqdQ
 zNVWpFcv6GFJuKt2ZlrT3rhsdjuMLKNQ1g3kAAAA=
X-Change-ID: 20261215-mt7530-isolation-0918e0ffd9bd
To: "Chester A. Unal" <chester.a.unal@arinc9.com>, 
 Daniel Golle <daniel@makrotopia.org>, Andrew Lunn <andrew@lunn.ch>, 
 Vladimir Oltean <olteanv@gmail.com>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
Cc: =?utf-8?q?Ar=C4=B1n=C3=A7_=C3=9CNAL?= <arinc.unal@arinc9.com>, 
 Wojciech Drewek <wojciech.drewek@intel.com>, 
 Matthias Schiffer <mschiffer@universe-factory.net>, netdev@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, Gleb Pesin <dormancygrace@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797340862; l=3059;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=wNZZZO2g1KDAfScL5vBs2tgEUMETMT8dvfOnl4X3FH4=;
 b=a9gQUQxLJTDnrH0VeeglLZVoahEgidgnahUR5DbhJFF2Yq0vdNoHY+mBW+yz26y2lNI/VsHPL
 cjQbpY+7nSPD/JjINejdynTt6jVS+iPugb/Y1E+gZ1d1Gz8SfXOlBoU
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

After two isolated ports leave a bridge, their cached isolation
flags survive. Enslaving them again with default bridge port flags
still leaves each peer out of the other's forwarding matrix. DSA
does not include BR_ISOLATED in the flags it inherits or clears.

Read the bridge port flag on join before computing membership. This
also handles a port that is already isolated when offload starts.
Clear the cached flag on leave and update it under reg_mutex together
with the port matrix.

I found this while reviewing the MT7620 DSA RFC with OpenAI Codex
(GPT-6), which also helped implement and test the fix. In a local
KUnit test in QEMU I attached two netdevs to a Linux bridge, called
the driver callbacks to isolate both, detached them and rejoined
with isolation off. With an in-memory regmap, both masks contained
only the CPU port before the fix. With the fix they also included
the peer, even after cycling port enablement.

I tested the same transitions on a WE826-T2 with the MT7620 RFC
stack. I did not run networking selftests or test a discrete MT7530
or MT7531.

Fixes: 3d49ee2127c2 ("net: dsa: mt7530: add support for bridge port isolation")
Signed-off-by: Gleb Pesin <dormancygrace@gmail.com>
---
 drivers/net/dsa/mt7530.c | 7 +++++--
 1 file changed, 5 insertions(+), 2 deletions(-)

diff --git a/drivers/net/dsa/mt7530.c b/drivers/net/dsa/mt7530.c
index d5a199293f78..9cc3032bc5fa 100644
--- a/drivers/net/dsa/mt7530.c
+++ b/drivers/net/dsa/mt7530.c
@@ -1539,9 +1539,8 @@ mt7530_port_bridge_flags(struct dsa_switch *ds, int port,
 		struct dsa_port *dp = dsa_to_port(ds, port);
 		struct net_device *bridge_dev = dsa_port_bridge_dev_get(dp);
 
-		priv->ports[port].isolated = !!(flags.val & BR_ISOLATED);
-
 		mutex_lock(&priv->reg_mutex);
+		priv->ports[port].isolated = !!(flags.val & BR_ISOLATED);
 		mt7530_update_port_member(priv, port, bridge_dev, true);
 		mutex_unlock(&priv->reg_mutex);
 	}
@@ -1554,10 +1553,13 @@ mt7530_port_bridge_join(struct dsa_switch *ds, int port,
 			struct dsa_bridge bridge, bool *tx_fwd_offload,
 			struct netlink_ext_ack *extack)
 {
+	struct dsa_port *dp = dsa_to_port(ds, port);
+	struct net_device *brport = dsa_port_to_bridge_port(dp);
 	struct mt7530_priv *priv = ds->priv;
 
 	mutex_lock(&priv->reg_mutex);
 
+	priv->ports[port].isolated = br_port_flag_is_set(brport, BR_ISOLATED);
 	mt7530_update_port_member(priv, port, bridge.dev, true);
 
 	/* Set to fallback mode for independent VLAN learning */
@@ -1712,6 +1714,7 @@ mt7530_port_bridge_leave(struct dsa_switch *ds, int port,
 	mutex_lock(&priv->reg_mutex);
 
 	mt7530_update_port_member(priv, port, bridge.dev, false);
+	priv->ports[port].isolated = false;
 
 	/* When a port is removed from the bridge, the port would be set up
 	 * back to the default as is at initial boot which is a VLAN-unaware

---
base-commit: eb71efcafb3c9422025a4c79fcb55afabd859e15
change-id: 20261215-mt7530-isolation-0918e0ffd9bd

Best regards,
--  
Gleb Pesin <dormancygrace@gmail.com>

