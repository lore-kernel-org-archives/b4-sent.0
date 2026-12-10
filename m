From: Ramses de Norre <ramses@well-founded.dev>
Subject: [PATCH net-next v4 0/2] bonding: reseed the ARP monitor when it
 starts
Date: Thu, 10 Dec 2026 14:01:50 +0200
Message-Id: <20261210-bonding-arp-reseed-v4-0-9c4f41d83123@well-founded.dev>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/33Nwa7CIBAF0F8xrB1TBl4VV/6HeYvCDIox1EBFX
 0z//WHduKgub2buuQ+ROQXOYrt4iMQl5NDHGvRyIdyxiweGQDULbLCV2EiwfaQQD9ClCyTOzAQ
 OtVvbH2+MV6IWL4l9uE/oXkQeIPJ9EL+vS77aE7vhaT5/jyEPffqb9oucGt+mioQGzEaT7pQx0
 tndjc9n8P01EtOKuEw7Bd8lNSthlYi1cdgpayV/kNS71M5KqkreGtla1yBhOyON4/gPhAKA/Ws
 BAAA=
X-Change-ID: 20261201-bonding-arp-reseed-c24c7b5f99f3
To: Jay Vosburgh <jv@jvosburgh.net>, Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Jakub Kicinski <kuba@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>, Jiri Bohac <jbohac@suse.cz>, 
 Eric Dumazet <edumazet@kernel.org>, Willem de Bruijn <willemb@google.com>, 
 Simon Horman <horms@kernel.org>
Cc: netdev@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-kselftest@vger.kernel.org, Nikolay Aleksandrov <razor@blackwall.org>, 
 Hangbin Liu <hangbin.liu@linux.dev>, Shuah Khan <shuah@kernel.org>, 
 Ramses de Norre <ramses@well-founded.dev>, 
 Hangbin Liu <hangbin.liu@linux.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796904117; l=2003;
 i=ramses@well-founded.dev; s=20260817; h=from:subject:message-id;
 bh=H6AFFsfZAO/ArTHrk36rTA0Ymf2aNxin4xrIsngkKV4=;
 b=evzKMZ37lsgPix+gKFNUp8dGpEwvNdCW6lWHBEPjD6MIUEwlS2NwJxQVCIe+DcVpntnWVpxTi
 k+M/zzLs3PjC/mMzlogD2y1+uhsukvsBXh1aMAvC//iwTULm0mk+1+p
X-Developer-Key: i=ramses@well-founded.dev; a=ed25519;
 pk=1vBXHBVeJBMaC+2Zuonl0QQhEgGIQHERyF5RZNnrCmw=
X-Endpoint-Received: by B4 Relay for ramses@well-founded.dev/20260817 with auth_id=957
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The ARP monitor timestamps are seeded at enslave time. When the monitor
starts later, those seeds can be stale and the first monitor run takes
the UP slaves down. This is the follow-up announced in the v5 cover
letter of the last_rx series. It targets net-next because it builds on
that series.

Patch 1 reseeds the slaves when the monitor starts. Patch 2 adds a
selftest that fails without it.

Link: https://lore.kernel.org/netdev/20261030-bonding-last-rx-v5-0-0b9b653f2f94@well-founded.dev/

Signed-off-by: Ramses de Norre <ramses@well-founded.dev>
---
Changes in v4:
- Rebase onto net-next (Willem).
- Patch 2: pick up Hangbin's Reviewed-by.
- Link to v3: https://patch.msgid.link/20261206-bonding-arp-reseed-v3-0-fb916bc02d26@well-founded.dev

Changes in v3:
- Patch 1: require netif_running() for a fresh seed (Sashiko).
- Shorten comments and commit messages.
- Link to v2: https://patch.msgid.link/20261203-bonding-arp-reseed-v2-0-de49c2a3bb1e@well-founded.dev

Changes in v2:
- Patch 1: only give a fresh seed to a slave that is UP and has
  carrier, only move the others back (Sashiko).
- Patch 2: use net/lib.sh (Hangbin).
- Link to v1: https://patch.msgid.link/20261201-bonding-arp-reseed-v1-0-984d4a3991cb@well-founded.dev

---
Ramses de Norre (2):
      bonding: reseed the ARP monitor when it starts
      selftests: bonding: test that the ARP monitor keeps UP slaves when it starts

 drivers/net/bonding/bond_main.c                    |  83 +++++++++---
 drivers/net/bonding/bond_options.c                 |   6 +-
 include/net/bonding.h                              |   1 +
 .../testing/selftests/drivers/net/bonding/Makefile |   1 +
 .../drivers/net/bonding/bond_arp_monitor_start.sh  | 145 +++++++++++++++++++++
 5 files changed, 214 insertions(+), 22 deletions(-)
---
base-commit: 5985a2e69cba41183cdcf35cc7f5295bd8a4300e
change-id: 20261201-bonding-arp-reseed-c24c7b5f99f3

Best regards,
--  
Ramses de Norre <ramses@well-founded.dev>

