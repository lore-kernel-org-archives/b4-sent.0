From: Gleb Pesin <dormancygrace@gmail.com>
Date: Thu, 31 Dec 2026 09:09:53 +0000
Subject: [PATCH net 1/2] net: dsa: mt7530: select the token bucket mode on
 MT7531
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-mt7530-tbf-net-v1-1-782ad4fb1fc8@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798708194; l=3200;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=ojJ2reQa0bx2SP1N7QJ2e0gW3Z4ELPdZU9UvDU3I3sc=;
 b=MG9vNEprVOaKNBEtpM8AmDfyK+cwCV2RUSflB7BcRMtX7AYMYWzYsnrBy5FLJFeQV7+NDI7BG
 b9Xp4xrYAyrDLBlwyu2ahuorBvkbWIX05f8wUD8dVkv8sv/I8YJHM+1
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The TBF offload programs the egress rate limit register with the
token bucket mode bit of MT7530, bit 7. MT7531 selects the mode with
bit 14, and without it the port shapes to a rate that does not depend
on the configured one.

Set bit 14 instead of bit 7 on MT7531 and on the switch of MT7988.
The MediaTek switch utility builds the value this way for both.

Tested on a ZBT-Z8102AX (MT7981B with MT7531AE) with iperf3 through
lan1 at 1 Gbit/s, on net/main with and without this patch.
UDP is 1400 byte datagrams offered at 600 Mbit/s, rates in Mbit/s:

             before                    after
  tbf rate   register     TCP    UDP   register     TCP    UDP
  none       0x00000000   578    596   0x00000000   650    595
  50mbit     0x061a828f   13.4   13.7  0x061ac20f   46.7   47.7
  100mbit    0x0c35828f   13.4   13.7  0x0c35c20f   93.5   95.4
  deleted    0x0000078f   582          0x0000470f   622

The TCP rate without a limit is bound by the CPU and varies between
runs. More rates were measured with the patch on top of 52ea7895c5:

  tbf rate   register     TCP    UDP
  1mbit      0x001fc70f   0.94   0.96
  20mbit     0x0271c20f   18.9   19.1
  500mbit    0x3d09c20f   471    476

The rates are those of the payload. With the headers, the FCS, the
preamble and the inter-frame gap, 100mbit comes to about 99.8 Mbit/s
on the wire, both for 1400 byte and for 158 byte datagrams.

MT7988 is changed on the strength of the vendor utility alone and was
not run. The value written on MT7530, MT7621, EN7581, AN7583 and
EN7528 stays as it was; none of these was run either.

Claude (Fable 5.2) assisted with the analysis and the changelog.

Fixes: 2e570cd187e3 ("net: dsa: mt7530: Add TBF qdisc offload support")
Cc: Lorenzo Bianconi <lorenzo@kernel.org>
Signed-off-by: Gleb Pesin <dormancygrace@gmail.com>
---
 drivers/net/dsa/mt7530.c | 3 +++
 drivers/net/dsa/mt7530.h | 2 ++
 2 files changed, 5 insertions(+)

diff --git a/drivers/net/dsa/mt7530.c b/drivers/net/dsa/mt7530.c
index 75a5fbfe2ca2..07c4751566d9 100644
--- a/drivers/net/dsa/mt7530.c
+++ b/drivers/net/dsa/mt7530.c
@@ -3358,6 +3358,9 @@ static int mt753x_tc_setup_qdisc_tbf(struct dsa_switch *ds, int port,
 		      FIELD_PREP(ERLCR_EXP_MASK, tick) |
 		      ERLCR_TBF_MODE_MASK |
 		      FIELD_PREP(ERLCR_MANT_MASK, 0xf);
+		/* MT7531 selects the token bucket with another bit. */
+		if (priv->id == ID_MT7531 || priv->id == ID_MT7988)
+			val ^= ERLCR_TBF_MODE_MASK | MT7531_ERLCR_TBF_MODE;
 		regmap_write(priv->regmap, MT753X_ERLCR_P(port), val);
 		break;
 	}
diff --git a/drivers/net/dsa/mt7530.h b/drivers/net/dsa/mt7530.h
index 2bbbe617b52e..fd87a15e216a 100644
--- a/drivers/net/dsa/mt7530.h
+++ b/drivers/net/dsa/mt7530.h
@@ -260,6 +260,8 @@ enum mt7530_vlan_egress_attr {
 #define MT753X_ERLCR_P(x)		(0x1040 + ((x) * 0x100))
 #define  ERLCR_CIR_MASK			GENMASK(31, 16)
 #define  ERLCR_EN_MASK			BIT(15)
+/* Token bucket mode of MT7531 and of the MT7988 switch */
+#define  MT7531_ERLCR_TBF_MODE		BIT(14)
 #define  ERLCR_EXP_MASK			GENMASK(11, 8)
 #define  ERLCR_TBF_MODE_MASK		BIT(7)
 #define  ERLCR_MANT_MASK		GENMASK(6, 0)

-- 
2.53.0

