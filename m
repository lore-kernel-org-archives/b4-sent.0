From: Anatoliy Oleinikov <admin@wizle.tech>
Subject: [PATCH net-next 0/4] net: bridge, dsa: pair the MDB additions and
 deletions
Date: Tue, 08 Dec 2026 20:16:07 +0000
Message-Id: <20261208-mdb-pair-v1-0-eb19e70f21de@wizle.tech>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAIdlGGsC/yWMQQqDMBBFryKzbmhMUEqvUrrIxFGn4CiTtAji3
 Zu0y/f/4x2QSJkS3JsDlD6ceJUC7aWBOAeZyPBQGJx1fevszSwDmi2wmr5z3lvf4YgRir4pjbz
 /Ug8QykZoz/D8P+mNL4q5lqqLIZFBDRLnOq3KE8t1CSxwnl8nPscglAAAAA==
X-Change-ID: 20261208-mdb-pair-65233035bfbc
To: netdev@vger.kernel.org
Cc: "David S. Miller" <davem@davemloft.net>, 
 Eric Dumazet <edumazet@kernel.org>, Jakub Kicinski <kuba@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>, Simon Horman <horms@kernel.org>, 
 Nikolay Aleksandrov <razor@blackwall.org>, Ido Schimmel <idosch@nvidia.com>, 
 Andrew Lunn <andrew@lunn.ch>, Vladimir Oltean <olteanv@gmail.com>, 
 Willem de Bruijn <willemb@google.com>, Jonathan Corbet <corbet@lwn.net>, 
 Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>, 
 =?utf-8?q?Jens_Emil_Schulz_=C3=98stergaard?= <jensemil.schulzostergaard@microchip.com>, 
 bridge@lists.linux.dev, linux-doc@vger.kernel.org, 
 Anatoliy Oleinikov <admin@wizle.tech>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796760969; l=5570;
 i=admin@wizle.tech; s=20261202; h=from:subject:message-id;
 bh=TIza7B36h2cccGSdZCxlXuYfEDay3Iadn0e+AHfRGL4=;
 b=wHMwIWID0grD2mtqkWqfIEJHsfIMlBEgo9SA10eeHjkiNpOcKWqR2tVgFnNjtjs2p3LFFFWFW
 5oBP1UY9HRqCCwFA65TVWW5gkrBjsqgpWWaoGGA2cRnvSIvdrRBZ7s2
X-Developer-Key: i=admin@wizle.tech; a=ed25519;
 pk=hbyYTn3b70/Mc+SQK74Eisxf7NdLpEDQYKQqi8345mA=
X-Endpoint-Received: by B4 Relay for admin@wizle.tech/20261202 with auth_id=1720
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A switch whose multicast entries are keyed by MAC address and VID cannot
tell apart IP groups that share a MAC address: when a port leaves one of
them, its driver removes the port from the entry the other group still
needs. Answering a review of the lan9645x driver that pointed this out
[1], Jens Emil Schulz Østergaard showed that the driver cannot count its
way out of it, as the bridge also notifies switchdev of changes to an
existing port group, and that the fix belongs in the bridge: either
notify switchdev only when a port group is created, or pass the group
address in the object. This series takes the first way. The driver went
in with a port mask per entry, as most DSA drivers have, and patch 4
fixes it along with them.

Patch 1 notifies switchdev only when the host or a port joins or leaves
a group. This also keeps the counts of DSA's CPU and DSA ports from
growing on every change. Patch 2 replays the whole MDB of a port that
joins or leaves the bridge, also with snooping disabled, and goes on
with the deletions past a failed one. Patch 3 processes the deferred
switchdev events before the deletions are replayed, so that a queued
addition does not follow them. Patch 4 counts the MDB entries of DSA
user ports, so that an entry stays on a port until its last group is
left. A user port's deletion of an entry the driver refused returns
-EOPNOTSUPP, which switchdev does not report as a failure, and an entry
the driver fails to delete is dropped all the same, as the bridge does
not retry.

What user space sees changes in one way: the notification of a replace
carries the offload flags the entry already had, and a replace no longer
retries an offload that failed.

The problem showed up on an RTL9301 switch, with the rtl_otto DSA driver
of OpenWrt, which is not upstream, and its MDB offload, which is not yet
merged there [2]. The series was tested there, backported to 6.18. The
port mask of 01:00:5e:01:01:01 in VLAN 3 was read from the switch after
each step:

- lan25 in 239.1.1.1 and 239.129.1.1, lan26 in 239.129.1.1, then lan25
  leaves 239.1.1.1: lan25 stays in the entry and gets 100 of 100
  datagrams sent to 239.129.1.1, against 0 of 100 before;
- (*, G) and (S, G) on one port: the port stays after the (S, G) is
  deleted and goes with the (*, G);
- a port group replaced twice, then deleted: the entry goes;
- a host join replaced, then deleted: the CPU port goes;
- IGMPv3 reports EXCLUDE {}, BLOCK {S}, then TO_IN {}: the entry goes
  after the last member queries;
- a port in a group leaves the bridge, with snooping enabled and with
  it disabled: the entry goes, and after the port is back, a group
  joined and left again leaves nothing behind;
- the host joins a group, snooping is disabled, a port leaves the
  bridge and comes back, snooping is enabled again and the host leaves:
  the entry goes, and no failed deletion is logged.

In an arm64 VM without KVM, bridge_mdb, bridge_mdb_host, bridge_mdb_max
and bridge_mdb_port_down pass with and without the series. In four runs
of bridge_igmp and bridge_mld on each kernel, their exclude timeout
tests failed every time, and their exclude -> block tests passed once or
twice out of four, with and without the series alike, which I put down
to the emulation being too slow for their timers.

On veth, which reaches switchdev with no driver behind it, a port group
added, replaced twice and deleted made 4 additions and 2 deletions
before the series and 2 and 2 with it; a host join added, replaced and
deleted made 2 and 1, then 1 and 1; and IGMPv3 reports EXCLUDE {},
BLOCK {S1} and ALLOW {S2} followed by a deletion made 6 and 3, then 3
and 3.

Patch 3 and the dropping of an entry in patch 4 came out of a review of
the series with an LLM. They were not seen at runtime, and none of these
tests exercises them.

Three cases of the replay stay as they were. It skips every group of a
port whose MAC address and VID match an addition still in the deferred
queue, so a port that joins a LAG already in the bridge can get one
addition for two groups. It replays host joins of (S, G) entries, which
are never notified, so the CPU port can get more additions than
deletions. And a replay of additions that fails partway is not undone,
so a port that fails to join keeps the entries it got.

The analysis, the code, the changelogs and this letter were drafted with
Claude Opus 5.5 (Anthropic), which also ran the tests. I reviewed all of
it and answer for it.

[1] https://lore.kernel.org/netdev/DN4BH0TO8KZ0.1PCZKO375ZQNV@microchip.com/
[2] https://github.com/openwrt/openwrt/pull/27138

---
Anatoliy Oleinikov (4):
      net: bridge: mdb: notify switchdev only when a group is joined or left
      net: bridge: switchdev: replay the whole MDB of a port
      net: bridge: switchdev: process deferred events before deletion replay
      net: dsa: count the MDB entries of user ports

 Documentation/networking/dsa/dsa.rst |  4 +++-
 net/bridge/br_mdb.c                  | 35 ++++++++++++++++++++++++++---------
 net/bridge/br_multicast.c            |  8 ++++----
 net/bridge/br_private.h              |  4 ++--
 net/bridge/br_switchdev.c            | 29 ++++++++++++++---------------
 net/dsa/switch.c                     | 27 +++++++++------------------
 6 files changed, 58 insertions(+), 49 deletions(-)
---
base-commit: 32f501970f1d0449b2f30e037de77afc8adc0689
change-id: 20261208-mdb-pair-65233035bfbc

Best regards,
--  
Anatoliy Oleinikov <admin@wizle.tech>

