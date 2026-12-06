From: John-Michael Mulesa <jmulesa@gmail.com>
Subject: [PATCH net-next v2 0/2] net: phy: realtek: add the mass production
 RTL8251B
Date: Sun, 06 Dec 2026 15:14:51 -0500
Message-Id: <20261206-rtl8251b-v2-0-754bb4264ad0@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/x3MQQrDIBAF0KsMf62gA5HUq4QuopmmA8UGlSKE3
 D3Qd4B3oklVaYh0ospPm34LIrEh5PdadrG6IRLYcfDsgq39M/Pkk12ddynnR8hpgyEcVV46/tW
 CIt0WGR3P67oBQpySF2QAAAA=
X-Change-ID: 20261206-rtl8251b-a010bcc96cbd
To: Andrew Lunn <andrew@lunn.ch>, Heiner Kallweit <hkallweit1@gmail.com>, 
 Russell King <linux@armlinux.org.uk>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: Daniel Golle <daniel@makrotopia.org>, 
 Markus Stockhausen <markus.stockhausen@gmx.de>, netdev@vger.kernel.org, 
 linux-kernel@vger.kernel.org, John-Michael Mulesa <jmulesa@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796588135; l=1760;
 i=jmulesa@gmail.com; s=20261206; h=from:subject:message-id;
 bh=zvd+8qxGufwrKC2+dU9v9zdpWdL4zrsR4lllv/K80Uk=;
 b=gwytUxH/8C71EKj0ea/MZgSrhesR9HmqfjyaKhotl8kT+Dp78xgjKyAZ/Nfve/13toIv0E1Qf
 01b9qANwibOAKUsInIr4PkuNm+z5UNKxe8xKxJ9D3D5cQdzk8LQfcTi
X-Developer-Key: i=jmulesa@gmail.com; a=ed25519;
 pk=hDIT5BRaH6tSc8yLh0uxKDfmJnrTP69RaxfO3tW+YME=
X-Endpoint-Received: by B4 Relay for jmulesa@gmail.com/20261206 with auth_id=1769
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver matches the PHY ID 0x001cc862 as the RTL8251B. Realtek's SDK
driver names that ID RTL8251BE, an engineering sample, and gives the
mass production RTL8251B the ID 0x001cc86a. Patch 1 renames the
existing driver to RTL8251BE, patch 2 adds the production RTL8251B as a
Clause 45 PHY.

Tested on a Sirivision SR-S5G3008 (RTL9303 switch with eight RTL8251B)
running OpenWrt's 6.18 kernel with both patches backported. All eight
PHYs report 0x001cc86a in MMD 1 and bind to the new driver. On the
connected port the link came up at 5 Gbit/s, and at 2.5 and 1 Gbit/s
with the advertisement limited through ethtool, and passed ping traffic
at each speed. I have no hardware reporting 0x001cc862, so the rename
itself is only build-tested (W=1).

Both patches were written with the help of an AI coding assistant
(Claude, claude-opus-5-5), which also compared the IDs against
Realtek's SDK driver, ran the tests and drafted the changelogs. I
reviewed the result.

Changes in v2:
- Patch 2: clear devices-in-package bit 0 in probe, so that phylib
  doesn't restart autonegotiation through Clause 22 (Sashiko)
- Patch 2: mention the host SerDes and the testing in the changelog
  (Sashiko)
- Link to v1: https://lore.kernel.org/r/20261201203114.1274260-1-jmulesa@gmail.com

---
John-Michael Mulesa (2):
      net: phy: realtek: rename the 0x001cc862 PHY to RTL8251BE
      net: phy: realtek: add support for the RTL8251B 5Gbps PHY

 drivers/net/phy/realtek/realtek_main.c | 35 ++++++++++++++++++++++++++++++----
 1 file changed, 31 insertions(+), 4 deletions(-)
---
base-commit: 76c4fde2458287eb92924f35fe7888e5fc427ed5
change-id: 20261206-rtl8251b-a010bcc96cbd

Best regards,
-- 
John-Michael Mulesa <jmulesa@gmail.com>

