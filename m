From: Gleb Pesin <dormancygrace@gmail.com>
Date: Fri, 25 Dec 2026 17:38:55 +0000
Subject: [PATCH net] net: dsa: mt7530: keep the filter ID when removing a
 VLAN member
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-mt7620-fid-net-1225-v1-1-47799c0c0c3f@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWM2wrCQAxEf6Xk2WB3oS36K+LDXlIbwVU2qwil/
 25S32YOM2cFocokcO5WqPRh4WfR4g4dpCWUGyFn7eB7PzrvB3y0afQ9zpyxUMOdTS4PFiicEuj
 zVWnm7269gK7g+ofyjndKzXw2i0EIYw0lLYYiaThKC7WZHrbtB+XMELeeAAAA
X-Change-ID: 20261225-mt7620-fid-net-1225-71d51225ea9c
To: "Chester A. Unal" <chester.a.unal@arinc9.com>, 
 Daniel Golle <daniel@makrotopia.org>, Andrew Lunn <andrew@lunn.ch>, 
 Vladimir Oltean <olteanv@gmail.com>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 DENG Qingfang <dqfext@gmail.com>
Cc: netdev@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 Gleb Pesin <dormancygrace@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798220336; l=3249;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=SGZI7wrTLdzME45oxGuukYpOoYFxPW63C6ptxGl5NDw=;
 b=WVlkLjwJYcRWUW38AbiWY8bLcW/tOsAADRVBrwMOfdpbdKwxnDYlXyjwuuaUKP4gYZjuVr1CN
 bevmktlmk4jBu63a5fgGXnIj1JC2ARI21U0V7yUIOEJFISHKHdBSD2F
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

All VLAN table entries use FID_BRIDGED, the filter ID for which
mt7530_stp_state_set() programs the port state. When a port is removed
from a VLAN that still has other members, mt7530_hw_vlan_del() rebuilds
the entry without the filter ID, so it falls back to FID_STANDALONE.
The STP state of the remaining ports no longer applies to that VLAN,
and a blocking port starts to forward its traffic.

Write FID_BRIDGED when updating the member list, as is done when adding
a port. mt7530_hw_vlan_del() is common to all switches supported by the
driver.

The issue was discovered by an AI coding assistant, Claude,
while reviewing a series that adds MT7620 support to this driver. It
also wrote the fix and drafted this changelog.

The issue was then reproduced on a ZBT WE826-T2 (MT7620A), with
userspace STP (a stub /sbin/bridge-stp) so that port states can be set
by hand:

  ip link add br0 type bridge vlan_filtering 1 vlan_default_pvid 0
  ip link set br0 type bridge stp_state 1
  ip link set br0 up
  for p in lan1 wan lan2; do
          ip link set $p master br0
          bridge vlan add dev $p vid 100
          bridge link set dev $p state 3
  done
  bridge link set dev lan1 state 4
  bridge vlan del dev lan2 vid 100

lan2 had no link, so its state change was rejected. Two hosts behind
lan1 and wan ping each other in VLAN 100. Before the last command none
of 4 pings passed. After it all 4 passed, and the filter ID of the VLAN
table entry had changed from 1 to 0. With the fix the filter ID stays 1
and none of 4 pings pass. All 4 pass once lan1 is set to forwarding
again.

MT7620 is not supported in mainline, so the test kernel carried the
out-of-tree switch, Ethernet and board support. That support does not
change the logic fixed here. No error injection was used. The fix was
not tested on the switches supported in mainline, and kernel selftests
were not run.

Fixes: 6087175b7991 ("net: dsa: mt7530: use independent VLAN learning on VLAN-unaware bridges")
Signed-off-by: Gleb Pesin <dormancygrace@gmail.com>
---
The library conversion in Christian Marangi's v25 [1] would keep the
filter ID as a side effect of using regmap fields. It has not been
merged, and this fix is suitable for stable.

The MT7620 series is posted as an RFC [2].

[1] https://lore.kernel.org/netdev/20261009161102.38961-1-ansuelsmth@gmail.com/
[2] https://lore.kernel.org/r/20261213-mt7620-dsa-rfc-draft-20261208-v5-0-04f79bebed10@gmail.com
---
 drivers/net/dsa/mt7530.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/net/dsa/mt7530.c b/drivers/net/dsa/mt7530.c
index f07b93afbde1..75a5fbfe2ca2 100644
--- a/drivers/net/dsa/mt7530.c
+++ b/drivers/net/dsa/mt7530.c
@@ -1933,7 +1933,7 @@ mt7530_hw_vlan_del(struct mt7530_priv *priv,
 
 	if (new_members) {
 		val = IVL_MAC | VTAG_EN | PORT_MEM(new_members) |
-		      VLAN_VALID;
+		      FID(FID_BRIDGED) | VLAN_VALID;
 		regmap_write(priv->regmap, MT7530_VAWD1, val);
 	} else {
 		regmap_write(priv->regmap, MT7530_VAWD1, 0);

---
base-commit: 1652daa01848c9abdb134ff73fcaa2b8dff9e647
change-id: 20261225-mt7620-fid-net-1225-71d51225ea9c

Best regards,
--  
Gleb Pesin <dormancygrace@gmail.com>

