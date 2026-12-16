From: MiaoMing Chen <miaomingc@proton.me>
Date: Thu, 17 Dec 2026 01:36:35 +0800
Subject: [PATCH net 2/2] selftests: net: check IPv6 prefix route selection
 in fib_tests.sh
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-fix-ipv6-prefix-route-type-v1-2-069e2edcc502@proton.me>
References: <20261217-fix-ipv6-prefix-route-type-v1-0-069e2edcc502@proton.me>
In-Reply-To: <20261217-fix-ipv6-prefix-route-type-v1-0-069e2edcc502@proton.me>
To: David Ahern <dsahern@kernel.org>, Ido Schimmel <idosch@nvidia.com>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>, 
 Shuah Khan <shuah@kernel.org>
Cc: David Ahern <dsahern@gmail.com>, netdev@vger.kernel.org, 
 linux-kselftest@vger.kernel.org, MiaoMing Chen <miaomingc@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=4680; i=miaomingc@proton.me;
 h=from:subject:message-id; bh=QSWR7ORBbNUvU3ATX1lQtVEy0B7qEJE9P7xCDlD8ZcU=;
 b=owGbwMvMwCV2o5rjz5/PbDsYT6slMWQrnVE5nX+i6+DaeO9Nx0MedzZOzt/SJvlLM8vws1QcT
 8tL+4qSjoksDGJcDJZiiizPn61tT+vK3haz26UMZg4rE8gQaZEGBiBgYeDLTcwrNdIx0jPVNtQz
 BDJ0jBi4OAVgqtOUGH4xfXkTtOimf5+TUHhCf+uia3Hv9S4Gb/yz45GnkYf/lGXHGP57tPcu/9a
 6//1Ps2zb88fa7tfyMugvOLJ382qvOYuSogW5AA==
X-Developer-Key: i=miaomingc@proton.me; a=openpgp;
 fpr=1FED23DDE64C59FA8A4433877AECF455131801AB
X-Endpoint-Received: by B4 Relay for miaomingc@proton.me/default with auth_id=1901
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Check that replacing a /128 preserves local delivery and that setting
noprefixroute removes only the unicast route. Also delete a peer
whose address matches a subnet-router anycast address and check that
the anycast route survives while the peer route disappears.

Run on a dummy device and, when available, a device in a VRF so the
routes share a table even on kernels with multiple IPv6 tables.

Before the fix, five checks failed on both the single-table kernel
and the VRF device. All six checks passed in each of the three
setups after the fix. Codex assisted with writing and running the test.

Signed-off-by: MiaoMing Chen <miaomingc@proton.me>
---
 tools/testing/selftests/net/fib_tests.sh | 77 ++++++++++++++++++++++++++++++--
 1 file changed, 74 insertions(+), 3 deletions(-)

diff --git a/tools/testing/selftests/net/fib_tests.sh b/tools/testing/selftests/net/fib_tests.sh
index e211ea5a945e..a9ffb68d6fb9 100755
--- a/tools/testing/selftests/net/fib_tests.sh
+++ b/tools/testing/selftests/net/fib_tests.sh
@@ -8,9 +8,9 @@ ret=0
 
 # all tests in this script. Can be overridden with -t option
 TESTS="unregister down carrier nexthop suppress ipv6_notify ipv4_notify \
-       ipv6_rt ipv4_rt ipv6_addr_metric ipv4_addr_metric ipv6_route_metrics \
-       ipv4_route_metrics ipv4_route_v6_gw rp_filter ipv4_del_addr \
-       ipv6_del_addr ipv4_mangle ipv6_mangle ipv4_bcast_neigh fib6_gc_test \
+       ipv6_rt ipv4_rt ipv6_addr_metric ipv4_addr_metric ipv6_prefix_route \
+       ipv6_route_metrics ipv4_route_metrics ipv4_route_v6_gw rp_filter \
+       ipv4_del_addr ipv6_del_addr ipv4_mangle ipv6_mangle ipv4_bcast_neigh fib6_gc_test \
        ipv4_mpath_list ipv6_mpath_list ipv4_mpath_balance ipv6_mpath_balance \
        ipv4_mpath_balance_preferred ipv4_mpath_oif ipv4_mpath_oif_nh \
        ipv4_mpath_oif_vrf ipv6_mpath_oif ipv6_mpath_oif_nh ipv6_mpath_oif_vrf \
@@ -1477,6 +1477,76 @@ ipv6_addr_metric_test()
 	cleanup
 }
 
+ipv6_prefix_route_check()
+{
+	local dev=$1
+	local addr=2001:db8:101::1
+	local peer=2001:db8:102::
+	local routes="$IP -6 route show table all dev $dev"
+	local out
+
+	set -e
+	$IP -6 addr add $addr/128 dev $dev nodad
+	$routes type local exact $addr/128 | grep -q .
+	$routes type unicast exact $addr/128 | grep -q .
+	$IP -6 addr replace $addr/128 dev $dev nodad
+	set +e
+
+	$routes type local exact $addr/128 | grep -q .
+	log_test $? 0 "$dev: replace preserves the local route"
+	$routes type unicast exact $addr/128 | grep -q .
+	log_test $? 0 "$dev: replace preserves the prefix route"
+
+	addr=2001:db8:101::2
+	set -e
+	$IP -6 addr add $addr/128 dev $dev nodad
+	$routes type local exact $addr/128 | grep -q .
+	$routes type unicast exact $addr/128 | grep -q .
+	$IP -6 addr replace $addr/128 dev $dev nodad noprefixroute
+	set +e
+
+	$routes type local exact $addr/128 | grep -q .
+	log_test $? 0 "$dev: noprefixroute preserves the local route"
+	out=$($routes type unicast exact $addr/128) && [ -z "$out" ]
+	log_test $? 0 "$dev: noprefixroute removes the prefix route"
+
+	# Forwarding is enabled by setup(). Adding a /64 creates a
+	# subnet-router anycast route that can coincide with a peer route.
+	set -e
+	$IP -6 addr add 2001:db8:102::1/64 dev $dev nodad
+	$IP -6 addr add 2001:db8:103::1 peer $peer/128 dev $dev nodad
+	$routes type anycast exact $peer/128 | grep -q .
+	$routes type unicast exact $peer/128 | grep -q .
+	$IP -6 addr del 2001:db8:103::1 peer $peer/128 dev $dev
+	set +e
+
+	$routes type anycast exact $peer/128 | grep -q .
+	log_test $? 0 "$dev: deleting a peer preserves the anycast route"
+	out=$($routes type unicast exact $peer/128) && [ -z "$out" ]
+	log_test $? 0 "$dev: deleting a peer removes the unicast route"
+}
+
+ipv6_prefix_route_test()
+{
+	echo
+	echo "IPv6 prefix route type tests"
+
+	setup
+	ipv6_prefix_route_check dummy0
+
+	# A VRF puts host and prefix routes in the same table even with
+	# CONFIG_IPV6_MULTIPLE_TABLES enabled.
+	if $IP link add red up type vrf table 101 2>/dev/null; then
+		set -e
+		$IP link add dummy1 up master red type dummy
+		set +e
+		ipv6_prefix_route_check dummy1
+	else
+		echo "SKIP: Could not add a VRF device."
+	fi
+	cleanup
+}
+
 ipv6_route_metrics_test()
 {
 	local rc
@@ -3343,6 +3413,7 @@ do
 	ipv6_route_test|ipv6_rt)	ipv6_route_test;;
 	ipv4_route_test|ipv4_rt)	ipv4_route_test;;
 	ipv6_addr_metric)		ipv6_addr_metric_test;;
+	ipv6_prefix_route)		ipv6_prefix_route_test;;
 	ipv4_addr_metric)		ipv4_addr_metric_test;;
 	ipv4_del_addr)			ipv4_del_addr_test;;
 	ipv6_del_addr)			ipv6_del_addr_test;;

-- 
2.56.1

