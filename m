From: Dickson Wu <dickson.wu@certik.com>
Subject: [PATCH 6.1.y 0/2] Two security fixes for 6.1.y
Date: Fri, 11 Dec 2026 06:43:08 +0000
Message-Id: <20261211-rdma-bond-61-v1-0-8ef750bfa8b9@certik.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAHybG2sC/02NSw7CMAxEr1J5jUsdIFK5CmKRj0uDIKnigkBV7
 04CG5bzNPNmAeEcWODYLJD5GSSkWAJtGnCjiRfG4EsG1SlNigizvxu0KXrUhK7vB72z/tDteyi
 TKfMQXl/dCXRL7RvOPywPe2U3V1UtWiOMNpvoxoqEo59TumHl2/8LWNcPspeTQaQAAAA=
X-Change-ID: 20261211-rdma-bond-61-c99f63bd5049
To: stable@vger.kernel.org
Cc: Chris Mason <clm@meta.com>, Chuck Lever <chuck.lever@oracle.com>, 
 Anna Schumaker <anna.schumaker@hammerspace.com>, linux-nfs@vger.kernel.org, 
 linux-rdma@vger.kernel.org, Eric Dumazet <edumazet@google.com>, 
 Jakub Kicinski <kuba@kernel.org>, Jay Vosburgh <jv@jvosburgh.net>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, netdev@vger.kernel.org, 
 linux-wireless@vger.kernel.org, linux1394-devel@lists.sourceforge.net, 
 linux-wpan@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796971388; l=1884;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=COPVtTdkJzB49gh5HmP72y03VFCzLR4nyi+IF4bWKNI=;
 b=xVVZJCES59MboLKm+F3wtHUce+oOE/uNSKxEc9z+du9FZjZY2PFsPFKX6BHx3YwU8/llimQKp
 Ohtkbi1qPhQCacS0K+0PQg13FamY3m2TwFlqgDblH8GfVvpG6YFmvoS
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Two fixes that 6.6.y, 6.12.y and 6.18.y already have, both adapted
to 6.1.y. Each patch notes the difference and the tests that ran on
v6.1.194.

1. xprtrdma: Fix ep kref imbalance on ADDR_CHANGE (CVE-2026-72469)
2. bonding: prevent potential infinite loop in bond_header_parse()
   (CVE-2026-23451). This changes the header_ops->parse() signature,
   so 6.1.y's team, airo and hostap callbacks are updated too; with
   those, every header_ops parse implementation in 6.1.y is covered.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.

---
Chris Mason (1):
      xprtrdma: Fix ep kref imbalance on ADDR_CHANGE

Eric Dumazet (1):
      bonding: prevent potential infinite loop in bond_header_parse()

 drivers/firewire/net.c                             |  5 +++--
 drivers/net/bonding/bond_main.c                    |  8 +++++---
 drivers/net/team/team.c                            |  6 +++---
 drivers/net/wireless/cisco/airo.c                  |  3 ++-
 drivers/net/wireless/intersil/hostap/hostap_main.c |  1 +
 include/linux/etherdevice.h                        |  3 ++-
 include/linux/if_ether.h                           |  3 ++-
 include/linux/netdevice.h                          |  6 ++++--
 net/ethernet/eth.c                                 |  9 +++------
 net/ipv4/ip_gre.c                                  |  3 ++-
 net/mac802154/iface.c                              |  4 +++-
 net/phonet/af_phonet.c                             |  5 ++++-
 net/sunrpc/xprtrdma/verbs.c                        | 13 +++++++++++--
 13 files changed, 45 insertions(+), 24 deletions(-)
---
base-commit: 4560fa720c48d7341a248bbd0d722db71ba6b421
change-id: 20261211-rdma-bond-61-c99f63bd5049

Best regards,
--  
Dickson Wu <dickson.wu@certik.com>

