From: Weidong Wang <weidongw@illinois.edu>
Subject: [PATCH net 0/3] net: xgene: Fix three MDIO bus and PHY
 registration error paths
Date: Thu, 17 Dec 2026 15:29:36 -0600
Message-Id: <20261217-kbug-l2876-v1-0-d94a49a35915@illinois.edu>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAEBUJGsC/yWMwQqDMBAFf0XeuQGzglv6K6UHE1fdtqQlMSKI/
 25ajzMwsyFJVEm4VRuiLJr0EwrYSwU/dWEUo31hUE2tJcvm5fJo3nTl1lDX1N4xN9wLSvCNMuj
 6n90RZMbjlCm7p/j5t8G+H74iLpFzAAAA
X-Change-ID: 20261217-kbug-l2876-2a30cb7737de
To: Iyappan Subramanian <iyappan@os.amperecomputing.com>, 
 Keyur Chudgar <keyur@os.amperecomputing.com>, 
 Quan Nguyen <quan@os.amperecomputing.com>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Heiner Kallweit <hkallweit1@gmail.com>
Cc: Russell King <linux@armlinux.org.uk>, netdev@vger.kernel.org, 
 Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797542976; l=1422;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=cIZ0CLdgnBllktJ+5wb48bRd0dw4YOj0gb716z2J6Ak=;
 b=Uo6AvGL3kktE/77aS5eltoQAO6g4UUC62d4MREno7Pe5RXcjxhO/m27DnunMeERb26ksEL0jC
 G+GPjs1nIuKAL7PHGKMRhHHXhQkWn3dL/kE+QIN9oz1YHaTzkLbwNdX
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The probe error path of the X-Gene ethernet driver calls
xgene_enet_mdio_remove() with a NULL MDIO bus (patch 1).
xgene_mdiobus_register() leaves the bus registered on the two error
returns that follow mdiobus_register(), while its caller only calls
mdiobus_free() (patch 2). xgene_enet_phy_register() returns a freed
phy_device when phy_device_register() fails (patch 3).

The patches are ordered so that each failure ends in a path that an
earlier patch has fixed.

The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/net/ethernet/apm/xgene/xgene_enet_hw.o
  drivers/net/mdio/mdio-xgene.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.

---
Weidong Wang (3):
      net: xgene: Check for a NULL MDIO bus in xgene_enet_mdio_remove()
      net: xgene: Unregister the MDIO bus on xgene_mdiobus_register() errors
      net: mdio: xgene: Return NULL when PHY registration fails

 drivers/net/ethernet/apm/xgene/xgene_enet_hw.c | 11 +++++++++--
 drivers/net/mdio/mdio-xgene.c                  |  4 +++-
 2 files changed, 12 insertions(+), 3 deletions(-)
---
base-commit: 57f37cc793dcbf3dc40dd35493c128e2577eadd2
change-id: 20261217-kbug-l2876-2a30cb7737de

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

