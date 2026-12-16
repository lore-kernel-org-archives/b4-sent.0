From: MiaoMing Chen <miaomingc@proton.me>
Date: Thu, 17 Dec 2026 01:36:34 +0800
Subject: [PATCH net 1/2] ipv6: match only unicast routes in
 addrconf_get_prefix_route()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-fix-ipv6-prefix-route-type-v1-1-069e2edcc502@proton.me>
References: <20261217-fix-ipv6-prefix-route-type-v1-0-069e2edcc502@proton.me>
In-Reply-To: <20261217-fix-ipv6-prefix-route-type-v1-0-069e2edcc502@proton.me>
To: David Ahern <dsahern@kernel.org>, Ido Schimmel <idosch@nvidia.com>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>, 
 Shuah Khan <shuah@kernel.org>
Cc: David Ahern <dsahern@gmail.com>, netdev@vger.kernel.org, 
 linux-kselftest@vger.kernel.org, MiaoMing Chen <miaomingc@proton.me>, 
 stable@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=2147; i=miaomingc@proton.me;
 h=from:subject:message-id; bh=K8b1pMgRugyNJm3tHwnHINCRWyRlCdDTU3bxEIGKwTM=;
 b=owGbwMvMwCV2o5rjz5/PbDsYT6slMWQrnVGeOOdZyMrsowva2yTPeE9xuzJNWcRsjVfyhN3FX
 zYtP796QcdEFgYxLgZLMUWW58/Wtqd1ZW+L2e1SBjOHlQlkiLRIAwMQsDDw5SbmlRrpGOmZahvq
 GQIZOkYMXJwCMNXyzYwMcxadSvXWkedwnsvrHXnGepPwocMCVvbaXL+O/36x91n4Wob/EeI6J/p
 TCnkuT58s3FMSyKyqtU7MMZ5fUJW5SOlH6xpGAA==
X-Developer-Key: i=miaomingc@proton.me; a=openpgp;
 fpr=1FED23DDE64C59FA8A4433877AECF455131801AB
X-Endpoint-Received: by B4 Relay for miaomingc@proton.me/default with auth_id=1901
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Investigating Magic DNS timeouts in Rayfish revealed that assigning
the same IPv6 /128 to a TUN device twice removed its local route.
The address stays configured but incoming packets no longer get
delivered locally.

On a kernel with CONFIG_IPV6_MULTIPLE_TABLES disabled, reproduce
this in a fresh network namespace with:

  ip link set lo up
  ip link add d0 type dummy
  ip link set d0 up
  ip -6 addr replace 2001:db8::1/128 dev d0 nodad
  ip -6 addr replace 2001:db8::1/128 dev d0 nodad
  ip -6 route get 2001:db8::1 from 2001:db8::2 iif d0

The lookup selects d0. The local and prefix routes share a table
and, since the commit below, a device. The local route comes first
with metric zero. modify_prefix_route() mistakes it for the prefix
route and deletes it when comparing it with the default metric of
256. A VRF puts both routes in the same table too.

The same lookup can delete a subnet-router anycast route when
removing a peer. Skip non-unicast entries so the search can reach
the route type installed by addrconf_prefix_route().

Reproduced in QEMU/KVM on unmodified kernels without fault injection.
With the fix, the lookup returns a local route. The new fib_tests.sh
prefix route test and the address metric test passed with single and
multiple tables, including the VRF cases in the new test. Codex
assisted with analysis, implementation and testing.

Fixes: 4832c30d5458 ("net: ipv6: put host and anycast routes on device with address")
Link: https://github.com/rayfish/rayfish/pull/309
Cc: stable@vger.kernel.org
Signed-off-by: MiaoMing Chen <miaomingc@proton.me>
---
 net/ipv6/addrconf.c | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/net/ipv6/addrconf.c b/net/ipv6/addrconf.c
index 656bf1ea26da..84108d48537c 100644
--- a/net/ipv6/addrconf.c
+++ b/net/ipv6/addrconf.c
@@ -2546,6 +2546,9 @@ static struct fib6_info *addrconf_get_prefix_route(const struct in6_addr *pfx,
 		goto out;
 
 	for_each_fib6_node_rt_rcu(fn) {
+		if (rt->fib6_type != RTN_UNICAST)
+			continue;
+
 		/* prefix routes only use builtin fib6_nh */
 		if (rt->nh)
 			continue;

-- 
2.56.1

