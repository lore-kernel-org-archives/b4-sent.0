From: Gleb Pesin <dormancygrace@gmail.com>
Subject: [PATCH RFC nf-next v3 0/2] netfilter: flowtable: expire stale
 direct source MACs
Date: Thu, 17 Dec 2026 18:04:13 +0000
Message-Id: <20261217-mt7620-nf-flowtable-mac-submit-20261209-v3-0-237b73b34876@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/5WOwW7CMBBEfwX53KXxBpzAqRISH9Br1YPtrBOj2
 KlsN6VC+XecABLH9jizs2/mwiIFS5HtVxcWaLTRDj6L8mXFdCd9S2CbrBkWKDgWNbhUCSzAGzD
 98JOk6gmc1BC/lbMJ7rkdbHBTl0hYikqyTPsKZOx5afpg78fD7GWIp3Nin7d7RpxIp7luvioZC
 VSQXnezlWRoKb0+fnKgszEN4XfZPvIF/O+ZIwcOQutyS6YSefRb66Tt13pwy6wRn7hc/J2LUED
 dIFK9M6rR9MydpukKA+YsrHkBAAA=
X-Change-ID: 20261208-mt7620-nf-flowtable-mac-submit-20261209-424832e2367a
To: netfilter-devel@vger.kernel.org, 
 Pablo Neira Ayuso <pablo@netfilter.org>
Cc: Florian Westphal <fw@strlen.de>, Phil Sutter <phil@nwl.cc>, 
 coreteam@netfilter.org, "David S. Miller" <davem@davemloft.net>, 
 Eric Dumazet <edumazet@kernel.org>, Jakub Kicinski <kuba@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>, Simon Horman <horms@kernel.org>, 
 netdev@vger.kernel.org, Shuah Khan <shuah@kernel.org>, 
 linux-kselftest@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Florian Fainelli <florian.fainelli@broadcom.com>, 
 syzbot@syzkaller.appspotmail.com, Gleb Pesin <dormancygrace@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797530658; l=4983;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=JK//dv15I+AC6EBzzM6AFBV2zrlioGzgX/v2Gpaxtl8=;
 b=qIX01KkKSL13xGlQL9Th/TGA0i0PwcVsnkmcvB2NvdKp8r3s2uqkIRWTIeMXneWhWLTOJNcXG
 zG24VCO1SRNA7+h4/rF03z5pQhFAEDE07jHiMqD7z5WRyMBjqGyucpO
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When a bridge changes its MAC address, a busy offloaded flow can
keep sending frames with the old source even after the peer updates
its neighbour entry. The same cached source goes into hardware
rewrite actions.

Patch 1 records which device supplied the address. It uses a per-net
generation counter to avoid looking up devices on every GC pass.
The notifier only advances the counter. This avoids the workqueue
dependency syzbot reported on v1 during bonding failover [1]. The
syzbot tag follows the request in that report.

This is still asynchronous. Packets may carry the old source until
GC and hardware teardown complete. Pending hardware work can delay
the check. An unrelated local address change can cause up to two
lookups per routed flow on the next eligible pass. Is this a
reasonable trade-off? I have not benchmarked large tables.

Patch 2 needs direct transmit in both directions. A cached dst in
the opposite direction can mask the bug by invalidating the flow.
That is why the test uses two bridges on one router instead of
extending test_bridge() in nft_flowtable.sh.

This revision targets nf-next, which has Marek's tunnel fix
ada5902116b4. On v2, IPIP over PPPoE and VLAN put the tunnel's
local IPv4 address in the source MAC. On nf-next and v3 the VLAN
supplies the address. A separate PPPoE test with the VLAN in a
different network namespace now stays on the slow path.

Florian's bridge revalidation patch [2] also checks the router MAC
for untagged bridges. This series covers VLAN uppers and standalone
ports but does not check FDB moves. Pablo's v15 [3] checks the
destination for NEIGH. I tested both this series alone and a merge
with all four v15 patches, removing a duplicate include in the merge.

In x86-64 QEMU the new test failed on nf-next and passed with v3.
Both v3 builds passed nft_flowtable.sh (54 checks), the four UDP
cases, VLAN, bonding and tunnel tests. I also ran the bridge, VLAN,
bonding, tunnel and cross-namespace cases with lockdep and PROVE_RCU.

On a WE826-T2 with separate MT7620 DSA and PPE development drivers,
the receiver saw one transition to the new source in each of four
IPv4 NAT and four routed IPv6 bidirectional TCP tests. There were
TCP retransmissions. Two IPv6 tests had three of four hardware
directions bound before and after the change. Both directions of
one connection hashed to a pair with one reserved slot. A control
with two usable slots had all four directions bound.

OpenAI Codex (GPT-6) helped investigate the v2 review, implement
both patches, run the tests and draft these messages. The task was
to reproduce the reported issues and verify the changes on a WE826.

[1] https://lore.kernel.org/r/6b2253e9.4d0c2b3a.33b95a.0002.GAE@google.com
[2] https://lore.kernel.org/r/20261209203411.1103378-5-florian.fainelli@broadcom.com
[3] https://lore.kernel.org/r/20261217004214.3393410-3-pablo@netfilter.org

---
Changes in v3:
- Target nf-next and keep the first Ethernet source and its index
  together. Decline direct offload for a foreign source namespace.
- Move the indices out of the lookup tuples. On x86-64 and arm64
  the tuple shrinks from 128 to 120 bytes compared with v2. The
  full flow stays at 312 bytes. On MIPS32 the tuple shrinks from
  120 to 116 bytes and the full flow grows from 272 to 276 bytes.
- Check sources only after an address change or unregister event
  in this netns. Sample the generation before resolving either path.
- Use socat for both peers and return SKIP for missing kernel
  support. These changes address the Sashiko review of v2.
- Link to v2: https://lore.kernel.org/r/20261216-mt7620-nf-flowtable-mac-submit-20261209-v2-0-8d22e89fbdce@gmail.com

Changes in v2:
- Replace synchronous notifier cleanup with direct source checks.
- Point Fixes at the introduction of the cached direct source.
- Add a software regression test.
- Link to v1: https://lore.kernel.org/r/20261208-mt7620-nf-flowtable-mac-submit-20261209-v1-1-6cc35ef76424@gmail.com

---
Gleb Pesin (2):
      netfilter: flowtable: expire direct flows with a stale source MAC
      selftests: netfilter: check source MAC changes on a bridged flow

 include/net/netfilter/nf_flow_table.h              |   4 +-
 include/net/netns/flow_table.h                     |   3 +
 net/netfilter/nf_flow_table_core.c                 |  40 ++++++-
 net/netfilter/nf_flow_table_path.c                 |  27 ++---
 net/netfilter/nf_tables_api.c                      |   8 ++
 net/netfilter/nft_flow_offload.c                   |   7 ++
 tools/testing/selftests/net/netfilter/Makefile     |   1 +
 .../selftests/net/netfilter/nft_flowtable_mac.sh   | 117 +++++++++++++++++++++
 8 files changed, 193 insertions(+), 14 deletions(-)
---
base-commit: 994089a3fa3882f27f4bed9fc5815ee7df502e88
change-id: 20261208-mt7620-nf-flowtable-mac-submit-20261209-424832e2367a

Best regards,
--  
Gleb Pesin <dormancygrace@gmail.com>

