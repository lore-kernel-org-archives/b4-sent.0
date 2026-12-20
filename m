From: Willie Wiholm <willie.wiholm@tritechsolutions.se>
Subject: [PATCH net v2 0/2] net: phy: dp83867: fix Wake-on-LAN without a
 PHY IRQ
Date: Sun, 20 Dec 2026 16:16:15 +0100
Message-Id: <20261220-wol-net-v2-0-d8cf66d9a264@tritechsolutions.se>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAD/xJ2sC/2WOwQrDIBBEfyXsuRY1bYI95T9KDhLXuhBica1tC
 f57JdceZ+bxmB0YEyHDrdshYSGmuLWgTx0swW4PFORaBi31oJQexTuuYsMslPToetOb68VCo58
 JPX0O0x0aAHMrA3GO6XvYizqmP1FRQopxMFZb741yfsqJMi6B4/rK7Q6fGWGutf4ALoOBWK0AA
 AA=
X-Change-ID: 20261127-wol-net-10fed393954a
To: Andrew Lunn <andrew@lunn.ch>, Heiner Kallweit <hkallweit1@gmail.com>, 
 Russell King <linux@armlinux.org.uk>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Thomas Haemmerle <thomas.haemmerle@wolfvision.net>
Cc: netdev@vger.kernel.org, 
 Willie Wiholm <willie.wiholm@tritechsolutions.se>, stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797779776; l=2915;
 i=willie.wiholm@tritechsolutions.se; s=20261220; h=from:subject:message-id;
 bh=NmYD+jZaBBRgSTm/HajaImqUlNkXrpN3j21q8D5WxB4=;
 b=JcS6DI5BngOoaRgMIbmM/o9Vh4E6L8nwJZQ6Uv3n570aZAzHK2U/rE661HomTdUo++g05Ad5S
 kQZDKrp0OXZACuaO+6+T/c/idvYch6vqodUJzpHdx01YFiwU7DEHdq8
X-Developer-Key: i=willie.wiholm@tritechsolutions.se; a=ed25519;
 pk=OoqT88/xZubgWQDfn2dJ4QEfhHib/3AqEa5wiQs8a9c=
X-Endpoint-Received: by B4 Relay for willie.wiholm@tritechsolutions.se/20261220 with auth_id=1939
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Wake-on-LAN from S3 is broken on an Intel Elkhart Lake board (congatec
conga-SA7, dwmac-intel with a DP83867 over RGMII). The system does not
wake up from the first suspend after boot or after a link down/up, nor
from a suspend after a magic packet was received while running.

WoL only works after a previous S3 resume, because the firmware sets
INT_OE on resume and the driver does not reset the PHY again until the
next link up. This makes the bug look intermittent.

Patch 1 sets CFG3.INT_OE when WoL is enabled. Without a PHY IRQ the
driver enables the WoL interrupt in MICR but never makes INT/PWDN_N an
output, so the event cannot leave the PHY. The firmware sets INT_OE,
but the soft reset on attach clears it.

Patch 2 reads ISR before suspend. Nothing reads it when the PHY is
polled, so a magic packet received while the system is running leaves
the WoL interrupt latched, and the next suspend does not wake up.

In the RFC thread Andrew suggested exposing the PHY interrupt input of
the MAC as an interrupt controller. That would solve it for this board,
but every MAC driver used with a polled PHY would need the same, and it
only helps when the PHY INT pin is wired to the MAC. With a polled PHY
the driver would still enable a WoL interrupt that cannot leave the
PHY.

Tested on the board with net (a970e67a3d50), polled PHY, 1 Gbps, one
unicast magic packet sent after suspend:

- Without the patches, the first suspend after a cold boot did not wake
  up on the packet, and neither did a suspend after a magic packet had
  been received while running.
- With the patches, the first suspend after a cold boot, the one after
  that, two suspends after link down/up and two after a magic packet
  received while running all woke up within 2 s of the packet.
  Disabling WoL clears INT_OE again.

I used an AI coding assistant (Claude) for parts of the analysi, the
test automation and for drafting parts of the cover letter. 
I have reviewed the changes and tested them on the hardware.

Signed-off-by: Willie Wiholm <willie.wiholm@tritechsolutions.se>
---
Changes in v2:
- Post as PATCH instead of RFC.
- Rebase on net, no code changes.
- Retest on current net, with and without the patches.
- Drop the questions from the cover letter and describe why the polled
  case should be fixed separately from a MAC interrupt controller.
- Link to v1: https://patch.msgid.link/20261127-wol-net-v1-0-769a2aff91df@tritechsolutions.se

---
Willie Wiholm (2):
      net: phy: dp83867: set INT_OE when enabling Wake-on-LAN
      net: phy: dp83867: clear latched WoL interrupt before suspend

 drivers/net/phy/dp83867.c | 21 +++++++++++++++++++++
 1 file changed, 21 insertions(+)
---
base-commit: a970e67a3d506df5cde346100bfa6a81ff32ca72
change-id: 20261127-wol-net-10fed393954a

Best regards,
--  
Willie Wiholm <willie.wiholm@tritechsolutions.se>

