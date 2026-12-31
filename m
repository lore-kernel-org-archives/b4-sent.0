From: Gleb Pesin <dormancygrace@gmail.com>
Subject: [PATCH net 0/2] net: dsa: mt7530: two fixes for the TBF offload
Date: Thu, 31 Dec 2026 09:09:52 +0000
Message-Id: <20261231-mt7530-tbf-net-v1-0-782ad4fb1fc8@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWM2wrCMBBEf6Xss4u5YCP+ivQhSTc2glGyqwil/
 25i32aGM2cFppqJ4TKsUOmTOT9LK/owQFx8uRHmuXUwyozaWI0PcSerUELCQoLeuTQqd7bKEbT
 Tq1LK37/wCg2AaR/5He4Upas6FjwThupLXPoUqIUji6/SzbBtP6iLHEGZAAAA
X-Change-ID: 20261231-mt7530-tbf-net-a77f6078307e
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798708194; l=1158;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=O2bBEaBoGWKNNZkINd1wVt8vG67Pis77TqUb2S16Zw4=;
 b=kmDiyKiNGtATyEHur/lbJLk/8X/ndIwabOwcLGWXhB5SzyNXr4tP8jom9dXOGW7UD6DbJHAn3
 ZDQ2o+p0JnYBx+NvmnM82jOrb5UBxUb0rUU2riMvtlDN0qjOE9755KF
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Two fixes for the TBF qdisc offload of the MT7530 family, both found
on a ZBT-Z8102AX (MT7981B with MT7531AE).

Patch 1: on MT7531 the token bucket mode is selected by another bit
than on MT7530, and without it a port is limited to about 13 Mbit/s
whatever the configured rate is.

Patch 2: replacing the qdisc by one with another handle removed the
limit that the new qdisc had just programmed.

Both were tested on that board on net/main, with and without the
patches; the numbers are in the changelogs. MT7988 is changed by
patch 1 on the strength of the vendor switch utility alone. No other
switch of the family was at hand.

Claude (Fable 5.2) assisted with the analysis and the changelogs.

---
Gleb Pesin (2):
      net: dsa: mt7530: select the token bucket mode on MT7531
      net: dsa: mt7530: keep the rate limit of a replaced TBF qdisc

 drivers/net/dsa/mt7530.c | 10 ++++++++++
 drivers/net/dsa/mt7530.h |  4 ++++
 2 files changed, 14 insertions(+)
---
base-commit: 32e1a480465c3651c2afcf064910df15726ba5c6
change-id: 20261231-mt7530-tbf-net-a77f6078307e

Best regards,
--  
Gleb Pesin <dormancygrace@gmail.com>

