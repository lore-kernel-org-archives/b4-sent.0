From: Anatoliy Oleinikov <admin@wizle.tech>
Subject: [PATCH net-next v3 0/4] net: bridge, dsa: track MDB memberships by
 cookie
Date: Sun, 27 Dec 2026 10:12:20 +0000
Message-Id: <20261227-mdb-pair-v3-0-689979a9b9e6@wizle.tech>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAITkMGsC/2WOzQ7CIBCEX6XhLMqCturJ9zAeoF3aNUoNYP1L3
 12oF43H2Zn5Zl8soCcMbFu8mMeBAvUuCTUrWN1p1yKnJmkmhSxBijU/N4ZfNHlerqRSQq2MNTV
 L8YtHS/cJtWcOI3d4j+zwccLVHLGOmZSzRgfkxmtXd/nUe2rJLc6aXHY7CrH3j+mnASbe//wAX
 HA0sMFKWAkN7m70POE8YmLm1UF+NQG+mjI1rbVgK7k0CuCnOY7jG5PER4wVAQAA
X-Change-ID: 20261208-mdb-pair-65233035bfbc
To: Jiri Pirko <jiri@resnulli.us>, Ivan Vecera <ivecera@redhat.com>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>, 
 Nikolay Aleksandrov <razor@blackwall.org>, Ido Schimmel <idosch@nvidia.com>, 
 Andrew Lunn <andrew@lunn.ch>, Vladimir Oltean <olteanv@gmail.com>, 
 Jonathan Corbet <corbet@lwn.net>, Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>, netdev@vger.kernel.org
Cc: netdev@vger.kernel.org, bridge@lists.linux.dev, 
 linux-doc@vger.kernel.org, Nikolay Aleksandrov <razor@blackwall.org>, 
 Ido Schimmel <idosch@nvidia.com>, Vladimir Oltean <olteanv@gmail.com>, 
 Andrew Lunn <andrew@lunn.ch>, 
 =?utf-8?q?Jens_Emil_Schulz_=C3=98stergaard?= <jensemil.schulzostergaard@microchip.com>, 
 Anatoliy Oleinikov <admin@wizle.tech>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798366349; l=6886;
 i=admin@wizle.tech; s=20261202; h=from:subject:message-id;
 bh=j2SGj+VFJwZhY2G0uB0Cqf0V54VG4v+nAJwX7YUzqyc=;
 b=a8XJ0lsMSsayKaMq9cDSCkjwJZFmQkAuhfhBEB9PrkJe9IXcJ/+grfQMc4dQcIqXSUTrpEgzp
 blQIjD4+zCbBUG3HOIQRDoHN7x56+lLnrFjG2E6gR/O8bX7j4q4ZHVe
X-Developer-Key: i=admin@wizle.tech; a=ed25519;
 pk=hbyYTn3b70/Mc+SQK74Eisxf7NdLpEDQYKQqi8345mA=
X-Endpoint-Received: by B4 Relay for admin@wizle.tech/20261202 with auth_id=1720
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A switch whose multicast entries are keyed by MAC address and VID cannot
tell apart IP groups that share a MAC address: when a port leaves one of
them, its driver removes the port from the entry the other group still
needs. Jens Emil Schulz Østergaard showed in a review of the lan9645x
driver [1] that the driver cannot count its way out of it, as the bridge
also notifies switchdev of changes to an existing port group.

v2 made the bridge notify only when a group is joined or left, and counted
the entries in DSA. Nikolay Aleksandrov showed on dsa_loop that a count
per MAC address and VID cannot be exact: it cannot tell the failed
addition of one group from the successful one of another, and neither can
the check that keeps the replay from repeating a queued addition. He
suggested to give each membership a cookie, which is what v3 does.

Patch 1 gives each port group and each host join a u64 cookie and passes
it in the MDB object. Patch 2 stops the notifications for changes that
the MDB object does not carry. A replace still notifies, with the same
cookie, so that it retries an offload that had failed. Patch 3 indexes
the MDB entries of DSA ports in an rhashtable. Patch 4 makes DSA count the
entries on all ports, and hold one reference per cookie: a repeated
addition does not take another one, and the deletion of a membership that
the port has not accepted does not drop the one of another group. What is
left of them when a port leaves a bridge, or fails to join it, is deleted
before the drivers are told that it leaves.

Drivers other than DSA see one new field, which they can ignore, and fewer
repeated additions.

The fix for the replay of the deletions, which stops at the first one that
fails, is sent separately to net: "net: bridge: switchdev: continue MDB
deletion replay on error". The series does not depend on it, but both
change the lines around the calls in br_switchdev_mdb_replay(), so merging
net into net-next will conflict there.

One case stays as it was. When the last port leaves an L2 group that the
host has joined as well, br_multicast_sg_del_exclude_ports(), which is
meant for (S, G) entries, clears host_joined without a notification. The
host entry then stays in switchdev. With patch 4, DSA deletes it when the
port leaves the bridge.

Tested in an arm64 virtme-ng VM on net-next (all four patches build
cleanly with W=1 individually):

- bridge_mdb.sh, bridge_mdb_host.sh, bridge_mdb_port_down.sh,
  bridge_igmp.sh (17/17) and bridge_mld.sh (15/15) all pass.
  bridge_mdb_max.sh passes 67/73; the 6 failures are in
  test_maxgroups_too_low() on ctl4/ctl6, where the test script itself
  calls bridge_maxgroups_errmsg_check_cfg instead of ..._${CFG} on a
  control-plane add that has no netlink extack.
- On veth with ftrace on switchdev_port_obj_{add,del}: a port group
  added, replaced twice (including source_list) and deleted makes 4
  additions and 2 deletions; a host join added, replaced and deleted
  makes 2 and 1; IGMPv3 EXCLUDE {}, BLOCK {S1}, ALLOW {S2} followed by
  delete makes 3 additions and 3 deletions (down from 6 and 3).
- On dsa_loop with test-only MDB ops (supporting -ENOSPC injection on
  port_mdb_add) and a test-only knob to skip the deletion replay, traced
  with dsa_mdb_* events:
  - two groups sharing one MAC (239.1.1.1, 239.129.1.1) produce add_hw,
    add_bump (refcount 2), del_drop (1), del_hw;
  - failed add of G1 (-ENOSPC), successful add of G2 on the same MAC,
    then del of G1 leaves G2 untouched (no driver call); del of G2 calls
    del_hw;
  - failed add of G1 (-ENOSPC), then replace retries and succeeds
    (add_hw); a second replace on the offloaded G1 is a no-op (same
    cookie); del calls del_hw;
  - host join on br0 takes references on the CPU port, host replace is a
    no-op, host del drops them cleanly;
  - port leave with and without the deletion replay removes both
    references, and re-joining and re-adding hits add_hw, with no kernel
    warnings.

The code, the changelogs and this letter were drafted with Claude
(Anthropic).

[1] https://lore.kernel.org/netdev/DN4BH0TO8KZ0.1PCZKO375ZQNV@microchip.com/

Changes in v3:
- Identify memberships by a u64 cookie in struct switchdev_obj_port_mdb
  instead of counting per MAC address and VID (Nikolay Aleksandrov).
- Compare the cookie in the replay's check for queued additions and on
  the completion of an offload.
- Notify switchdev of a replace again, with the same cookie, so that it
  still retries a failed offload, as mlxsw needs. The changes of the
  offload flags in v2's patch 1 are gone with that.
- Do not pass the host joins that (S, G) entries inherit from (*, G) to
  switchdev, neither in the replay nor in a deletion through netlink.
- Drop v2's patch 2. The replay stays off while snooping is disabled, as
  lan966x and mlxsw need. Its other part, going on past a failed
  deletion, is the separate fix for net.
- Look up the MDB entries of DSA ports in an rhashtable instead of a list.
- Undo an addition on the other switches of the tree and on the conduit if
  one of them refuses it, and let a deletion reach all switches even if
  one fails it.
- Delete the leftovers of a port before DSA_NOTIFIER_BRIDGE_LEAVE, also
  when joining the bridge fails, and delete them from the DSA links of
  other switches, the CPU port and the conduit too.
- Update all comments on the address tracepoints, and dsa.rst.
- Link to v2: https://lore.kernel.org/netdev/20261211-mdb-pair-v2-0-fff1f724b311@wizle.tech/

---
Anatoliy Oleinikov (4):
      net: switchdev, bridge: add membership cookie to MDB objects
      net: bridge: mdb: notify switchdev only on membership changes
      net: dsa: index port MDB entries in an rhashtable
      net: dsa: track bridge MDB memberships by cookie on all ports

 Documentation/networking/dsa/dsa.rst |  16 ++-
 include/net/dsa.h                    |  15 +-
 include/net/switchdev.h              |   6 +
 net/bridge/br_mdb.c                  |  12 +-
 net/bridge/br_multicast.c            |  29 +++-
 net/bridge/br_private.h              |   7 +-
 net/bridge/br_switchdev.c            |  30 ++--
 net/dsa/dsa.c                        |  20 +++
 net/dsa/port.c                       | 259 +++++++++++++++++++++++++++--------
 net/dsa/port.h                       |   9 +-
 net/dsa/switch.c                     | 167 ++++++++++++++++++----
 net/dsa/switch.h                     |   8 ++
 net/dsa/trace.h                      |  24 ++--
 net/dsa/user.c                       |   2 +-
 net/switchdev/switchdev.c            |   1 +
 15 files changed, 477 insertions(+), 128 deletions(-)
---
base-commit: 52ea7895c537e60cb3b6e15831ab729d3f9fac2e
change-id: 20261208-mdb-pair-65233035bfbc

Best regards,
--  
Anatoliy Oleinikov <admin@wizle.tech>

