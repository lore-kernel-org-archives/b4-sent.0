From: Weidong Wang <weidongw@illinois.edu>
Subject: [PATCH net v3 0/3] net: xgene: Fix three MDIO bus and PHY
 registration error paths
Date: Wed, 30 Dec 2026 21:59:24 -0600
Message-Id: <20261230-kbug-l2876-v3-0-7708486d51db@illinois.edu>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIABzTNWsC/22NQQ6CMBREr0K6toa2QK0r72FcFPqBr6SYFhoN4
 e6WulHjcibz3izEg0Pw5JgtxEFAj6ONQewy0vTadkDRxEx4zivGmaS3eu7owA+yolyLvKmlFNI
 AicDdQYuPJDsTCxO5vEs/11dopk2zzXr00+ie6TKwNP5nD4zm1KhCF0qLUrHyhMOAdkS/BzMnd
 +AfNGdfNI80ayNrWlXnoH7odV1f+CQLcvwAAAA=
X-Change-ID: 20261217-kbug-l2876-2a30cb7737de
To: Iyappan Subramanian <iyappan@os.amperecomputing.com>, 
 Keyur Chudgar <keyur@os.amperecomputing.com>, 
 Quan Nguyen <quan@os.amperecomputing.com>, Andrew Lunn <andrew@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Heiner Kallweit <hkallweit1@gmail.com>
Cc: Russell King <linux@armlinux.org.uk>, netdev@vger.kernel.org, 
 Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798689564; l=2077;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=5qk55wycTuId7x6d5XzRkjw/ONMHbkaqAcmRbwbVL9k=;
 b=v5LAFiryuZ/HXimg+1Q32BZc1gL2IYUl7B/xtk84iBdE63si5M2eaa/DcM8mHUqVv5KfO52QJ
 XAWNKsyZ862BzqnPMdMcyRX2TiqEvWDT5qnB/k33ImSJdlnhonH9E5a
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

Changes in v3:
- Rebased on net (context change from commit 093f2c353462); no
  functional change.
- v2: https://lore.kernel.org/all/20261221-kbug-l2876-v2-0-1f49adf9b0e9@illinois.edu/

Changes in v2:
- 1/3: fix the probe error labels instead of a NULL check (Andrew)
- 2/3: read the PHY address before mdiobus_register() (Andrew)
- 3/3: add Andrew's Reviewed-by
- v1: https://lore.kernel.org/all/20261217-kbug-l2876-v1-0-d94a49a35915@illinois.edu/

The fix and the changelog were drafted with AI assistance (Claude Code),
then reviewed by the submitter.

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
base-commit: 146365b7a8ae10f9e6999e057e25fc890288c20b
change-id: 20261217-kbug-l2876-2a30cb7737de

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

