From: Gleb Pesin <dormancygrace@gmail.com>
Subject: [PATCH RFC nf-next v5 0/2] netfilter: flowtable: expire stale
 direct source MACs
Date: Wed, 23 Dec 2026 08:29:14 +0000
Message-Id: <20261223-mt7620-nf-flowtable-mac-submit-20261209-v5-0-e66747d525dc@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/5XPzU7EIBAH8FfZcHa0DF2gnkxMfACvxgPQYYvph
 ylY12z67tK6h2ZP9Tgf/ObPhUUaA0X2eLiwkaYQw9Dn4nh3YK4x/Ykg1LlmWKDkWGjokpJYQO/
 Bt8N3MrYl6IyD+GW7kOC6V0GJpRZIKKQyLGufI/lwXi+9sdeX56WXkZ7Oib3/zTPxQS4t55apN
 ZHAjqZ3zdIavA8umPbh+go4Ii57TYhpGH/WL0x89f+dduLAQTonjuSVzNmfTp0J7b0bujXdhBu
 Xy/0uQgG6RiRdeVs7unXF1lX7XZFdFMoqYUWplbx1y61b7XfLxTVcGMHLyhm9ded5/gX/frkoM
 AIAAA==
X-Change-ID: 20261208-mt7620-nf-flowtable-mac-submit-20261209-424832e2367a
To: netfilter-devel@vger.kernel.org, 
 Pablo Neira Ayuso <pablo@netfilter.org>, 
 Willem de Bruijn <willemb@google.com>
Cc: Florian Westphal <fw@strlen.de>, Phil Sutter <phil@nwl.cc>, 
 coreteam@netfilter.org, "David S. Miller" <davem@davemloft.net>, 
 Eric Dumazet <edumazet@kernel.org>, Jakub Kicinski <kuba@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>, Simon Horman <horms@kernel.org>, 
 netdev@vger.kernel.org, Shuah Khan <shuah@kernel.org>, 
 linux-kselftest@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Florian Fainelli <florian.fainelli@broadcom.com>, 
 Julius Bairaktaris <julius@bairaktaris.de>, 
 Gleb Pesin <dormancygrace@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798014558; l=4792;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=CXVDNrrrbCeXED7AEVmkRYpMePgQYxxw7mZgJuP7mSQ=;
 b=0O4mtGE+pbdTIvrnUYxthdQMdrknn60239k4yGqjR3BGqvvj1brrE79FZyuOsNRnN5KuSdRWn
 7kec9XI4trfCFhKqRQIFOcNje0IvFjLhLrRN309tCmbOG3pdYRo8rtx
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When a bridge changes its MAC address, an offloaded flow can keep
sending frames with the old source even after the peer updates its
neighbour entry. The same cached source goes into hardware rewrite
actions.

Patch 1 records the device that supplied each direct source address.
It checks for changes during route GC. The source can remain stale
until the next GC pass and hardware teardown.

The v4 generation check in generic GC and the table user count in
generic teardown depended on the namespace outliving deferred act_ct
cleanup. Drop both dependencies. Use 32 counters per namespace (128
bytes plus alignment padding), indexed by the source ifindex.
This trades two generation reads per bidirectional direct flow per
pass for fewer lookups and writes when unrelated devices disappear.
An ifindex collision can still cause extra checks for that bucket.

Patch 2 covers a bridge and a VLAN upper on a bridge. Both cases
fail on 73726e7bf8e6 and pass with patch 1. I also tested the relevant
parts of Florian Fainelli's Northstar v4 (patches 3 through 5)
on this base. They fixed the plain bridge case, but the VLAN case
still used the old source. The two series overlap on plain bridges.

Both cases passed together with those changes after merging
uses_bridge in nf_flow_table_path.c. Both also passed with Julius
Bairaktaris's v12 roaming changes and their prerequisite after
a manual merge preserving the bridge encapsulation index.
All twenty roaming cases passed in four groups of five, with
fixed MTUs and transfer size. The unmodified long runner reached
its QEMU time limit.

In x86-64 QEMU the full flowtable test, UDP, VLAN, bond, tunnel,
PPP, cross-namespace, repeated address changes and veth churn
passed. Creating, querying and deleting standalone tc ct actions
also passed. In a separate GCC 14 build, tc ct commit processed
bidirectional TCP, conntrack reported OFFLOAD, and three namespaces
were removed while their TCP sessions were active. The tests also
passed on the unmodified base. No kernel warnings were observed.
With KASAN, lockdep and DEBUG_ATOMIC_SLEEP enabled, active tc ct
cleanup, ICMP, standalone actions and both source MAC tests passed.

On a WE826-T2 with local MT7620 DSA and PPE development drivers,
I ran three bidirectional IPv4 NAT and routed IPv6 tests from RAM.
The receiver saw one transition to the new source in each case.
All four directions were bound before and after the address
change except in one IPv6 run. Both directions of one connection
hashed to the same pair with one reserved slot. Only three of
four directions were bound in each snapshot despite both flows
showing HW_OFFLOAD. The development drivers are outside this series.

OpenAI Codex (GPT-6) assisted with the revisions, tests and changelog.

Changes in v5:
- Rebase on nf-next and compare with the Northstar v4 path changes.
- Isolate counters from adjacent fields and acquire only on a
  generation mismatch in GC.
- Add a VLAN upper case alongside the plain bridge test.
- Keep namespace accesses out of generic table GC and destruction.
- Drop the racy users check and group events by source ifindex.
- Sample the generation before copying each direct source address.
- Remove the obsolete intermediate source address and both writes.
- Preserve skip and failure status while running the remaining tests.
- Link to v4: https://lore.kernel.org/r/20261219-mt7620-nf-flowtable-mac-submit-20261209-v4-0-2a13a3149ca8@gmail.com

Changes in v4:
- Place the generation beside mutable net namespace fields.
- Count active flowtables and filter irrelevant netdev events.
- Sample the generation once per GC walk; skip non-direct flows.
- Put the regression in nft_flowtable.sh without conntrack userspace.
- Preserve bridge path source handling alongside Julius v12.
- Link to v3: https://lore.kernel.org/r/20261217-mt7620-nf-flowtable-mac-submit-20261209-v3-0-237b73b34876@gmail.com

---
Gleb Pesin (2):
      netfilter: flowtable: expire direct flows with a stale source MAC
      selftests: netfilter: check source MAC changes on a bridged flow

 include/net/netfilter/nf_flow_table.h              |   5 +-
 include/net/netns/flow_table.h                     |  14 ++
 net/netfilter/nf_flow_table_core.c                 |  47 ++++++-
 net/netfilter/nf_flow_table_path.c                 |  36 +++--
 net/netfilter/nf_tables_api.c                      |  10 ++
 .../selftests/net/netfilter/nft_flowtable.sh       | 152 +++++++++++++++++++++
 6 files changed, 250 insertions(+), 14 deletions(-)
---
base-commit: 73726e7bf8e67ff0c71e4034a23d16afb6412304
change-id: 20261208-mt7620-nf-flowtable-mac-submit-20261209-424832e2367a

Best regards,
--  
Gleb Pesin <dormancygrace@gmail.com>

