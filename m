From: Weidong Wang <weidongw@illinois.edu>
Subject: [PATCH net v2 0/3] net: xgene: Fix three MDIO bus and PHY
 registration error paths
Date: Mon, 21 Dec 2026 16:42:36 -0600
Message-Id: <20261221-kbug-l2876-v2-0-1f49adf9b0e9@illinois.edu>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAF2rKWsC/22Nyw6CMBREf4XctTW0PGpZ+R+GRaFXuEqKaQvRE
 P7dUrcuZ3LmzAYeHaGHJtvA4UqeZhuDOGXQj9oOyMjEDCIXNRdcsme3DGwSF1kzoYu876QspEG
 Ig5fDO72T7AYWA7S/0i/dA/twaA5sJB9m90mXK0/wP/vKWc6MKnWpdFEpXl1pmsjO5M9oFmj3f
 f8CjIzJs74AAAA=
X-Change-ID: 20261217-kbug-l2876-2a30cb7737de
To: Iyappan Subramanian <iyappan@os.amperecomputing.com>, 
 Keyur Chudgar <keyur@os.amperecomputing.com>, 
 Quan Nguyen <quan@os.amperecomputing.com>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Heiner Kallweit <hkallweit1@gmail.com>
Cc: Russell King <linux@armlinux.org.uk>, netdev@vger.kernel.org, 
 Weidong Wang <weidongw@illinois.edu>, Andrew Lunn <andrew@lunn.ch>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797892957; l=1924;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=971DCDu4TZmxIfme6qyXM9jIfy/SWRQywyh1BVe5Bcs=;
 b=mc/losmP5bRVDMbLG3sosmMV7BJJeCw7uPNHiuhBuiMlPvIXSYV3Xe6vmQWcLhHRFxrCG9QPY
 22MOUiA1O7jDZ0zWB6S3M409UMEQg7fvKaewXJjrH45AdBdajKULC86
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The probe error path of the X-Gene ethernet driver calls
xgene_enet_mdio_remove() when the MDIO bus was never set up, with a
NULL bus pointer (patch 1). xgene_mdiobus_register() leaves the bus
registered on the two error returns that follow mdiobus_register(),
while its caller only calls mdiobus_free() (patch 2).
xgene_enet_phy_register() returns a freed phy_device when
phy_device_register() fails (patch 3).

Patch 3 turns a failed PHY registration into an error return of
xgene_mdiobus_register() and xgene_enet_mdio_config(), so the fixes
for those two error paths come first.

Changes in v2:
- 1/3: fix the probe error labels instead of a NULL check (Andrew)
- 2/3: read the PHY address before mdiobus_register() (Andrew)
- 3/3: add Andrew's Reviewed-by
- v1: https://lore.kernel.org/all/20261217-kbug-l2876-v1-0-d94a49a35915@illinois.edu/

The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/net/ethernet/apm/xgene/xgene_enet_hw.o
  drivers/net/ethernet/apm/xgene/xgene_enet_main.o
  drivers/net/mdio/mdio-xgene.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.

---
Weidong Wang (3):
      net: xgene: Remove the MDIO bus in probe only after it was set up
      net: xgene: Do not leave the MDIO bus registered on errors
      net: mdio: xgene: Return NULL when PHY registration fails

 drivers/net/ethernet/apm/xgene/xgene_enet_hw.c   | 14 ++++++++------
 drivers/net/ethernet/apm/xgene/xgene_enet_main.c |  9 ++++++---
 drivers/net/mdio/mdio-xgene.c                    |  4 +++-
 3 files changed, 17 insertions(+), 10 deletions(-)
---
base-commit: 8092f60a2062c617212ef365fc78259a89286a02
change-id: 20261217-kbug-l2876-2a30cb7737de

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

