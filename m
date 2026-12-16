From: Gleb Pesin <dormancygrace@gmail.com>
Subject: [PATCH RFC nf v2 0/2] netfilter: flowtable: expire stale direct
 source MACs
Date: Wed, 16 Dec 2026 16:40:24 +0000
Message-Id: <20261216-mt7620-nf-flowtable-mac-submit-20261209-v2-0-8d22e89fbdce@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/5VOSw6CMBC9Cpm1o1C0oCsTEw/g1rAodQo1tJi2o
 sZwdwt6AZfv/97gyWnysEve4GjQXvc2ArZIQLbCNoT6EjGwlPGMpSWaUHCWolWouv4RRN0RGiH
 R32ujA/58W1yzdZkzYjkvBMS2myOln/PSGU7Hw8RZBdVXiukryTAtTUItPGHthJXtRAXhGgqra
 I9aq33o3Wt+PGRz3d/nhgwz5FLmG1IFj1f3jRG6W8reQDWO4weMBK1JFwEAAA==
X-Change-ID: 20261208-mt7620-nf-flowtable-mac-submit-20261209-424832e2367a
To: netfilter-devel@vger.kernel.org, 
 Pablo Neira Ayuso <pablo@netfilter.org>
Cc: Florian Westphal <fw@strlen.de>, Phil Sutter <phil@nwl.cc>, 
 coreteam@netfilter.org, "David S. Miller" <davem@davemloft.net>, 
 Shuah Khan <shuah@kernel.org>, linux-kselftest@vger.kernel.org, 
 linux-kernel@vger.kernel.org, 
 Florian Fainelli <florian.fainelli@broadcom.com>, 
 syzbot@syzkaller.appspotmail.com, Gleb Pesin <dormancygrace@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797439226; l=4334;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=SvttEKI8GySSPu7gHdHjqjGyk60ndol63F/RkN02UqY=;
 b=yQ574f0iZOnJgf0B7D/biFFqqyAy01WdsBmq+OeYQ7IRyUzLh3TSIoYZ4i91PFzSkm+AvJ8pz
 eGCN2zu6tDaB3xktxsxDqRER7iRUSCq+XwM/8QM9EXW2Tq557SHFp/d
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

An offloaded TCP stream can keep using the old source MAC after a
bridge address change even when the peer has updated its neighbour
entry. The transmitting port can differ from the device supplying
that address.

syzbot reported a workqueue dependency warning with v1 [1]. A
balance-alb failover reproduced it here. The bond monitor runs on a
reclaim-capable workqueue and ended up flushing flowtable GC work.
The notifier also missed upper devices and flows inserted after
the invalidation walk.

Patch 1 records the ifindex of the device supplying h_source.
The regular GC walk checks both directions of DIRECT flows. This
covers software forwarding and hardware source rewrites. Patch 2
adds a software regression test with a bridge on each side.

This overlaps with the router MAC check in Florian Fainelli's
bridge revalidation patch [2] for untagged bridges. This RFC also
handles VLAN uppers and standalone ports. It does not check FDB
moves. Would it make sense to share the source check?

Pablo's nf-next v14 [3] checks destination addresses for NEIGH.
There is a merge conflict with its first patch in the tuple union.
The resolution keeps the single out.ifidx from v14 and places
out.src_ifidx next to it. A separate nf-next build with this
resolution and the four v14 patches passed the bridge, VLAN and
bonding tests, all 54 nft_flowtable.sh checks and all four UDP
cases in QEMU.

The cost is up to two device lookups per direct flow per GC pass.
sizeof(struct flow_offload) went from 264 to 272 bytes on MIPS32
and from 296 to 312 on x86-64 and arm64 in the builds tested.
Large flow tables have not been benchmarked. RCU protects device
lifetime. A MAC read can still overlap an address change. Traffic
can use the old address until a GC pass and hardware teardown.
Pending work may delay this further. Is this trade-off acceptable?

On nf/main (6902a2bb708c) in x86-64 QEMU the two-bridge test failed
on the base and v1 and passed on v2. A separate VLAN-over-bridge
case failed on v1 and passed on v2. Only v1 triggered the bonding
warning. All 54 nft_flowtable.sh checks passed on both versions.
The syzbot tag follows the request in its v1 report.

On a WE826-T2 (MT7620N) with a separate development tree including
DSA and PPE drivers, the source MAC changed during bidirectional
TCP over IPv4 NAT and routed IPv6. In the last run, both updated
source rewrites were visible in the hardware table 799 ms and
588 ms after the address command returned, respectively. These
are polling observations. There were TCP retransmissions. In one
earlier IPv6 run only three of four hardware directions were bound
both before and after the change. The final run had all four for
each protocol.

Codex (OpenAI GPT-6) helped investigate the v1 feedback, implement
the fix and selftest, run the builds and tests and draft these
messages. The task was to address the review and verify the result
on a WE826-T2.

[1] https://lore.kernel.org/r/6b2253e9.4d0c2b3a.33b95a.0002.GAE@google.com
[2] https://lore.kernel.org/r/20261209203411.1103378-5-florian.fainelli@broadcom.com
[3] https://lore.kernel.org/r/20261216114830.3256632-2-pablo@netfilter.org

---
Changes in v2:
- Replace synchronous notifier cleanup with direct source checks.
- Point Fixes at the introduction of the cached direct source.
- Add a software regression test.
- Link to v1: https://lore.kernel.org/r/20261208-mt7620-nf-flowtable-mac-submit-20261209-v1-1-6cc35ef76424@gmail.com

---
Gleb Pesin (2):
      netfilter: flowtable: expire direct flows with a stale source MAC
      selftests: netfilter: check source MAC changes on a bridged flow

 include/net/netfilter/nf_flow_table.h              |   3 +-
 net/netfilter/nf_flow_table_core.c                 |   1 +
 net/netfilter/nf_flow_table_inet.c                 |  32 ++++++
 net/netfilter/nf_flow_table_path.c                 |  17 +++-
 tools/testing/selftests/net/netfilter/Makefile     |   1 +
 .../selftests/net/netfilter/nft_flowtable_mac.sh   | 108 +++++++++++++++++++++
 6 files changed, 157 insertions(+), 5 deletions(-)
---
base-commit: 6902a2bb708c4075d3de6ec18ab6a5864c4c1aa2
change-id: 20261208-mt7620-nf-flowtable-mac-submit-20261209-424832e2367a

Best regards,
--  
Gleb Pesin <dormancygrace@gmail.com>

