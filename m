From: huanglicheng <a2071264258@gmail.com>
Date: Fri, 18 Dec 2026 15:33:32 +0800
Subject: [PATCH net-next v2] bridge: match the leaving host when shortening
 the group timer
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-bridge-m2u-leave-v2-1-2e00a0a3a84f@gmail.com>
X-B4-Tracking: v=1; b=H4sIAMvhJGsC/3WNSw6CMBCGr0JmbQ1teMWV9zAs2mGEMVBMWxoM4
 e4WXLv8n98GnhyTh1u2gaPInmebhLpkgIO2PQnukgaVq0oqWQvjuEvupBYxko4kjEFtcmyoqEt
 Is7ejJ6/n5QMsBWFpDdD+Er+YF2E4Ho/uwD7M7nPSozwX/0FRCimKstFVUWlENPd+0jxecZ6g3
 ff9Cx+QEjjMAAAA
X-Change-ID: 20261217-bridge-m2u-leave-bbcab0c8e475
To: Nikolay Aleksandrov <razor@blackwall.org>, 
 Ido Schimmel <idosch@nvidia.com>, "David S. Miller" <davem@davemloft.net>, 
 Eric Dumazet <edumazet@kernel.org>, Jakub Kicinski <kuba@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>, Willem de Bruijn <willemb@google.com>, 
 Simon Horman <horms@kernel.org>
Cc: bridge@lists.linux.dev, netdev@vger.kernel.org, 
 huanglicheng <a2071264258@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797579219; l=4290;
 i=a2071264258@gmail.com; s=kernel-bridge-20261217; h=from:subject:message-id;
 bh=yPf1TuZskRs1GsmshQ+BRxW3czCtBu49dHDSf59nH28=;
 b=jJ68erIKemZHj5woldxSe9IQSmvGx36hpvlQePt0POnXWMS3+7rvA5yuNNBCaomhF8kHQZbgw
 haiH1iMfpEJDM5H79FucDrJuYtpF2AN8O8SDWysBq3xz/9EiI6R+yLh
X-Developer-Key: i=a2071264258@gmail.com; a=ed25519;
 pk=YCxLjS8qhsEAkciqhlYJqmehUp9V13HXprjDzOgjgjE=
X-Endpoint-Received: by B4 Relay for a2071264258@gmail.com/kernel-bridge-20261217 with auth_id=1903
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

With multicast-to-unicast enabled, a bridge can maintain multiple port
groups for the same multicast group and port, distinguished by source
MAC address.

The final loop in br_multicast_leave_group() only compares the port before
shortening a port group's timer. Unlike the preceding loop, it does not
use br_port_group_equal(). A Leave from one host can therefore shorten
an unrelated host's timer to the last-member interval. Without another
report, that unrelated host loses its membership prematurely.

Use br_port_group_equal() in the final loop as well. This matches the
leaving host when multicast-to-unicast is enabled and preserves the
port-only match when it is disabled.

This was investigated after multicast discovery failures were observed
on a deployed access point. Packet-capture analysis and code inspection
were assisted by a coding agent. A standalone network-namespace/veth
reproducer on Ubuntu kernel 7.0.0-42-generic confirmed that two IGMPv2
members with roughly 600 seconds remaining both fall to roughly two
seconds after only the second member sends a Leave. Both records then
expire. Fast leave was disabled; the bridge was its own querier.

The same reproducer was run in an isolated QEMU VM on net-next with
this fix and without it, using identical kernel configurations. Before
the fix both entries expired. After the fix only A expired, while B's
timer retained its original lifetime (596.38 seconds at the final check).
No kernel modifications or error injection were needed to reproduce the
bug before applying the fix. Kernel selftests were not run. The standalone
reproducer is included in the original report linked below.

The original multicast-to-unicast commit converted the earlier matching
loops to br_port_group_equal(), but left this final loop port-only.

Link: https://lore.kernel.org/netdev/20261217-bridge-m2u-leave-v1-1-458a646acccb@gmail.com/
Fixes: 6db6f0eae605 ("bridge: multicast to unicast")
Signed-off-by: huanglicheng <a2071264258@gmail.com>
---
Changes in v2:
- Target net-next and drop RFC, as suggested by Nikolay Aleksandrov.
- Rebase onto net-next d3b2e59b37b1; no functional code changes from v1.
- Repeat the before/after QEMU reproducer on this net-next base and
  update the testing description.
- Link to v1:
  https://lore.kernel.org/netdev/20261217-bridge-m2u-leave-v1-1-458a646acccb@gmail.com/

Thanks to Nikolay for reviewing v1 and suggesting net-next.

The standalone reproducer is included in v1. Two synthetic IGMPv2 hosts
join the same group through one bridge port with multicast-to-unicast
on and fast leave off. Only A leaves; B does not answer queries.

QEMU results on net-next d3b2e59b37b1, identical kernel configurations:
                            unpatched         patched
  Before A leaves:          599.59, 599.79 s   599.59, 599.79 s
  0.2 s after A leaves:        1.79,   1.79 s   599.38,   1.79 s
  3.2 s after A leaves:      no entries        596.38 s (B remains)

The x86_64 test kernels built with W=1. Kernel selftests were not run.
Both x86_64 allmodconfig and allyesconfig full builds were attempted
with W=1 and GCC 13.3.0, but hit an unrelated -Werror=format-truncation
in the unchanged kernel/locking/lockdep_proc.c:499. The complete
net/bridge/ subtree was separately built with W=1 under both configs.

Codex assisted source inspection, the reproducer, the one-line fix,
validation, and preparation of the commit message and submission.
---
 net/bridge/br_multicast.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/net/bridge/br_multicast.c b/net/bridge/br_multicast.c
index 907918b31..016ec1dfc 100644
--- a/net/bridge/br_multicast.c
+++ b/net/bridge/br_multicast.c
@@ -3862,7 +3862,7 @@ br_multicast_leave_group(struct net_bridge_mcast *brmctx,
 	for (p = mlock_dereference(mp->ports, brmctx->br);
 	     p != NULL;
 	     p = mlock_dereference(p->next, brmctx->br)) {
-		if (p->key.port != pmctx->port)
+		if (!br_port_group_equal(p, pmctx->port, src))
 			continue;
 
 		if (!hlist_unhashed(&p->mglist) &&

---
base-commit: d3b2e59b37b1d0ac7523f8af27388cd013f86b6a
change-id: 20261217-bridge-m2u-leave-bbcab0c8e475

Best regards,
--  
huanglicheng <a2071264258@gmail.com>

