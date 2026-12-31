From: Gleb Pesin <dormancygrace@gmail.com>
Date: Thu, 31 Dec 2026 09:09:54 +0000
Subject: [PATCH net 2/2] net: dsa: mt7530: keep the rate limit of a
 replaced TBF qdisc
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-mt7530-tbf-net-v1-2-782ad4fb1fc8@gmail.com>
References: <20261231-mt7530-tbf-net-v1-0-782ad4fb1fc8@gmail.com>
In-Reply-To: <20261231-mt7530-tbf-net-v1-0-782ad4fb1fc8@gmail.com>
To: "Chester A. Unal" <chester.a.unal@arinc9.com>, 
 Daniel Golle <daniel@makrotopia.org>, Andrew Lunn <andrew@lunn.ch>, 
 Vladimir Oltean <olteanv@gmail.com>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Russell King <linux@armlinux.org.uk>, Lorenzo Bianconi <lorenzo@kernel.org>, 
 netdev@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 Gleb Pesin <dormancygrace@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798708194; l=2977;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=mZKllcFSxlJS0h9Ak2SMf/yRtU8KxNieQUOhwNG8j7U=;
 b=hCz/P/gRk6tRB9UZ2xs+VfDAlx53GDf9v5IofOvWUFU0DQuIXPn0MCktEtI8TxivK0KJJ/pQk
 vTeGitcRJiBCS4m9nZK2WtwAppLNY0Y/EmzBOiICARKET0BAj/p4HoW
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When a TBF qdisc at the root of a port is replaced by one with
another handle, the new qdisc is set up before the old one is
destroyed. The offload takes the destruction for the removal of the
limit and disables the one that the new qdisc has just programmed.
The qdisc is still shown with its rate, but frames that the switch
forwards by itself are no longer limited.

On a ZBT-Z8102AX (MT7981B with MT7531AE), with 600 Mbit/s of UDP
routed to lan1 through the hardware flow table:

  tc qdisc add dev lan1 root handle 1: tbf rate 100mbit ...
      register 0x0c35c20f, 95.3 Mbit/s
  tc qdisc replace dev lan1 root handle 2: tbf rate 100mbit ...
      register 0x0000470f, about 596 Mbit/s

three times out of three. With this patch the second command leaves
0x0c35c20f in the register and 95.3 Mbit/s, also three times out of
three, and deleting the qdisc or replacing it by a pfifo removes the
limit.

Remember the handle of the qdisc that programmed the limit and ignore
the destruction of any other.

Claude (Fable 5.2) assisted with the analysis and the changelog.

Fixes: 2e570cd187e3 ("net: dsa: mt7530: Add TBF qdisc offload support")
Cc: Lorenzo Bianconi <lorenzo@kernel.org>
Signed-off-by: Gleb Pesin <dormancygrace@gmail.com>
---
 drivers/net/dsa/mt7530.c | 7 +++++++
 drivers/net/dsa/mt7530.h | 2 ++
 2 files changed, 9 insertions(+)

diff --git a/drivers/net/dsa/mt7530.c b/drivers/net/dsa/mt7530.c
index 07c4751566d9..f41a2e604631 100644
--- a/drivers/net/dsa/mt7530.c
+++ b/drivers/net/dsa/mt7530.c
@@ -3342,10 +3342,17 @@ static int mt753x_tc_setup_qdisc_tbf(struct dsa_switch *ds, int port,
 	switch (qopt->command) {
 	case TC_TBF_REPLACE:
 		rate = div_u64(p->rate.rate_bytes_ps, 1000) << 3; /* kbps */
+		priv->ports[port].tbf_handle = qopt->handle;
 		fallthrough;
 	case TC_TBF_DESTROY: {
 		u32 val, tick;
 
+		/* A qdisc that replaces this one is set up before this one
+		 * is destroyed. Leave its limit alone.
+		 */
+		if (qopt->handle != priv->ports[port].tbf_handle)
+			break;
+
 		regmap_update_bits(priv->regmap, MT753X_GERLCR, EGR_BC_MASK,
 				   EGR_BC_CRC_IPG_PREAMBLE);
 
diff --git a/drivers/net/dsa/mt7530.h b/drivers/net/dsa/mt7530.h
index fd87a15e216a..6897f65809a9 100644
--- a/drivers/net/dsa/mt7530.h
+++ b/drivers/net/dsa/mt7530.h
@@ -823,6 +823,7 @@ struct mt7530_fdb {
  * @pm:		The matrix used to show all connections with the port.
  * @pvid:	The VLAN specified is to be considered a PVID at ingress.  Any
  *		untagged frames will be assigned to the related VLAN.
+ * @tbf_handle:	Handle of the TBF qdisc that last set the egress rate limit
  * @sgmii_pcs:	Pointer to PCS instance for SerDes ports
  * @stats:	Cached port statistics for MDIO-connected switches
  */
@@ -831,6 +832,7 @@ struct mt7530_port {
 	bool isolated;
 	u32 pm;
 	u16 pvid;
+	u32 tbf_handle;
 	struct phylink_pcs *sgmii_pcs;
 	struct rtnl_link_stats64 stats;
 };

-- 
2.53.0

