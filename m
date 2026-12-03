From: Ramses de Norre <ramses@well-founded.dev>
Subject: [PATCH net-next v2 0/2] bonding: reseed the ARP monitor when it
 starts
Date: Thu, 03 Dec 2026 17:27:41 +0200
Message-Id: <20261203-bonding-arp-reseed-v2-0-de49c2a3bb1e@well-founded.dev>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32Nyw6DIBREf8XcdW8jaB901f9oXAhclKYBA0htj
 P9etfsuT2bmzAyRgqUIt2KGQNlG690K/FCA6lvXEVq9MvCSnxkvGUrvtHUdtmHAQJFIo+K1usi
 TEcJUsA6HQMZOu/QBjhI6mhI0vySO8kkqbc6t29uYfPjs/5nti39XmWGJ4lrruq2EYEre3/R6o
 fGj06SPmjI0y7J8AXjoSPvXAAAA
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796311662; l=2110;
 i=ramses@well-founded.dev; s=20260817; h=from:subject:message-id;
 bh=vWOFmE2R2jLMbwjkKf6HcoN355Pus91tvQ3hhjFnaXI=;
 b=WeslhCxV7DfaOz2denveD26Nrt0KFBdF5tYQKww1wAziKAArlb4PMb+rGy3EphFBwG4ULY/tz
 IAIRN0SSIUjAPxmnMtbv+KqgIld29JvtoO2Vgnn2vKNrbL431JNNDtd
X-Developer-Key: i=ramses@well-founded.dev; a=ed25519;
 pk=1vBXHBVeJBMaC+2Zuonl0QQhEgGIQHERyF5RZNnrCmw=
X-Endpoint-Received: by B4 Relay for ramses@well-founded.dev/20260817 with auth_id=957
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

bond_enslave() seeds the ARP monitor timestamps of a new slave. When the
monitor starts later, from bond_open() or when arp_interval is set on a
bond that uses miimon, those seeds are as old as the time since
enslavement. The first monitor run then takes the UP slaves down before
a single probe went out.

This is the follow-up I mentioned in the v5 cover letter of the last_rx
series, which is now in net-next.

Patch 1 reseeds the slaves when the monitor starts.

Patch 2 adds a selftest for both start paths. It fails without patch 1
and passes with it.

Link: https://lore.kernel.org/netdev/20261030-bonding-last-rx-v5-0-0b9b653f2f94@well-founded.dev/

Signed-off-by: Ramses de Norre <ramses@well-founded.dev>
---
Changes in v2:
- Patch 1: only give a fresh seed to a slave that is UP and has
  carrier. Only move the timestamps of other slaves back, so last_rx of
  an active slave that is not UP cannot pass its last_link_up (Sashiko).
- Patch 1: say that recv_probe can still be set when reseeding after a
  switch from the ARP monitor to miimon and back (Sashiko).
- Patch 2: use net/lib.sh instead of forwarding/lib.sh and drop
  setup_wait (Hangbin).
- Patch 2: fix the comment on why arp_validate is set separately
  (Sashiko).
- Link to v1: https://patch.msgid.link/20261201-bonding-arp-reseed-v1-0-984d4a3991cb@well-founded.dev

---
Ramses de Norre (2):
      bonding: reseed the ARP monitor when it starts
      selftests: bonding: test that the ARP monitor keeps UP slaves when it starts

 drivers/net/bonding/bond_main.c                    |  90 +++++++++---
 drivers/net/bonding/bond_options.c                 |   6 +-
 include/net/bonding.h                              |   1 +
 .../testing/selftests/drivers/net/bonding/Makefile |   1 +
 .../drivers/net/bonding/bond_arp_monitor_start.sh  | 151 +++++++++++++++++++++
 5 files changed, 227 insertions(+), 22 deletions(-)
---
base-commit: 02e8a63b4685a4321c60d562edabecc097f4a0d9
change-id: 20261201-bonding-arp-reseed-c24c7b5f99f3

Best regards,
--  
Ramses de Norre <ramses@well-founded.dev>

