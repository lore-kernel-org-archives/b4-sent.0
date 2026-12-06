From: Ramses de Norre <ramses@well-founded.dev>
Subject: [PATCH net-next v3 0/2] bonding: reseed the ARP monitor when it
 starts
Date: Sun, 06 Dec 2026 12:24:36 +0200
Message-Id: <20261206-bonding-arp-reseed-v3-0-fb916bc02d26@well-founded.dev>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/33NTQ6DIBAF4KsY1p1GwP7QVe/RdCEwKk0DBpTaG
 O9epJsuTJcvM+97MwnoDQZyKWbiMZpgnE2B7wqiutq2CEanTFjJjpSVFKSz2tgWat+Dx4CoQbF
 KneShEaLhJBV7j42ZMnojFgewOA3k/r2EUT5QDau5/nYmDM6/836kufFvKlIoQZwrXdVcCKrk9
 YXPJzRutBr1XmPMO5H9SnxTYknSWAnFai4lxQ1pWZYPzZZwwSEBAAA=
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796552678; l=1805;
 i=ramses@well-founded.dev; s=20260817; h=from:subject:message-id;
 bh=nDjv/k08RF3M+3ou7tBmbHwgZcYKEGw6aCizjEvRHmM=;
 b=m+MkArTkmHddj15fciEK6RTlsumYnAYl+HV18v3C6cMvJuUMlLE50sS84LhTESRmoKzrIMDMS
 +0j0G9KxbGQAIK7k/rb9VgiQZwijbqIWw961DlbWcRmdHp4vIUQ082I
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
base-commit: 02e8a63b4685a4321c60d562edabecc097f4a0d9
change-id: 20261201-bonding-arp-reseed-c24c7b5f99f3

Best regards,
--  
Ramses de Norre <ramses@well-founded.dev>

