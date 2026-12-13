From: Vincent Jardin <vjardin@free.fr>
Date: Sun, 13 Dec 2026 21:20:04 +0100
Subject: [PATCH net-next 2/2] selftests: net: test the dst cache of the ip
 lwtunnel states
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-vj_ip6_tun_dst_cache_v1-v1-2-46cc060776f6@free.fr>
References: <20261213-vj_ip6_tun_dst_cache_v1-v1-0-46cc060776f6@free.fr>
In-Reply-To: <20261213-vj_ip6_tun_dst_cache_v1-v1-0-46cc060776f6@free.fr>
To: David Ahern <dsahern@kernel.org>, Ido Schimmel <idosch@nvidia.com>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>, 
 Shuah Khan <shuah@kernel.org>
Cc: linux-kernel@vger.kernel.org, netdev@vger.kernel.org, 
 linux-kselftest@vger.kernel.org, Vincent Jardin <vjardin@free.fr>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797193208; l=12616;
 i=vjardin@free.fr; s=20260525; h=from:subject:message-id;
 bh=I31wjmi156D8ag532SM4P8T70JCHqbXsZGa9vXh66M0=;
 b=xD+8yKZm6x791pT1sz4ij5xFrfUvRH22eMtFZz5uYKUqrNsWM0TBgJOBnrNhaH8DhKSPGPMrS
 svgofomrGpTBr0yLOvRigrLKHfibPdoO7AlLhhJAQ208Rddr66VMtmM
X-Developer-Key: i=vjardin@free.fr; a=ed25519;
 pk=hppgLeFpGpKOi7LNwGEZ4jOYofJCoGd4Jf1ltAabiLw=
X-Endpoint-Received: by B4 Relay for vjardin@free.fr/20260525 with auth_id=871
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A bareudp device sends the packets of a route with "encap ip" or with
"encap ip6" to a remote that two paths reach.

- cache_test: the fib and fib6 tracepoints, in a trace instance of the
  test, count the FIB lookups of the tunnel: two per CPU at most with
  the cache, one per packet at least for packets with a mark, which do
  not use it

- xnet_test: a device that sends from another netns than the one of its
  routes does not fill the cache of an "encap ip6" state

- path_test: the route to the remote moves to the other path, and the
  packets follow it

- churn_test: STATES states whose caches are filled are replaced, lose
  the device of their route, and are deleted

Signed-off-by: Vincent Jardin <vjardin@free.fr>
---
 tools/testing/selftests/net/Makefile            |   1 +
 tools/testing/selftests/net/config              |   2 +
 tools/testing/selftests/net/lwt_ip_dst_cache.sh | 425 ++++++++++++++++++++++++
 3 files changed, 428 insertions(+)

diff --git a/tools/testing/selftests/net/Makefile b/tools/testing/selftests/net/Makefile
index 7f9f95094e0c..4ed8b92704f5 100644
--- a/tools/testing/selftests/net/Makefile
+++ b/tools/testing/selftests/net/Makefile
@@ -65,6 +65,7 @@ TEST_PROGS := \
 	l2tp.sh \
 	link_netns.py \
 	lwt_dst_cache_ref_loop.sh \
+	lwt_ip_dst_cache.sh \
 	macvlan_mcast_shared_mac.sh \
 	msg_zerocopy.sh \
 	nat6to4.sh \
diff --git a/tools/testing/selftests/net/config b/tools/testing/selftests/net/config
index 18dfb45fb914..ff6bf4e5ed29 100644
--- a/tools/testing/selftests/net/config
+++ b/tools/testing/selftests/net/config
@@ -16,6 +16,8 @@ CONFIG_DEBUG_FS=y
 CONFIG_DEBUG_INFO_BTF=y
 CONFIG_DEBUG_INFO_BTF_MODULES=n
 CONFIG_DUMMY=y
+CONFIG_ENABLE_DEFAULT_TRACERS=y
+CONFIG_FTRACE=y
 CONFIG_GENEVE=m
 CONFIG_GTP=m
 CONFIG_IFB=y
diff --git a/tools/testing/selftests/net/lwt_ip_dst_cache.sh b/tools/testing/selftests/net/lwt_ip_dst_cache.sh
new file mode 100755
index 000000000000..8f3aab6365d9
--- /dev/null
+++ b/tools/testing/selftests/net/lwt_ip_dst_cache.sh
@@ -0,0 +1,425 @@
+#!/bin/bash
+# SPDX-License-Identifier: GPL-2.0
+# Copyright (c) 2026 Vincent Jardin <vjardin@free.fr>, Free Mobile
+#
+# Test the dst cache of the lightweight tunnel states "encap ip" and
+# "encap ip6"
+#
+# A bareudp device carries 10.1.0.1 <-> 10.2.0.1 between two netns that two
+# paths connect.
+#
+#   local                                          remote
+#   lo      203.0.113.1, 2001:db8:9::1             203.0.113.2, 2001:db8:9::2
+#   veth_a  192.0.2.1, 2001:db8:a::1    ---------  192.0.2.2, 2001:db8:a::2
+#   veth_b  198.51.100.1, 2001:db8:b::1 ---------  198.51.100.2, 2001:db8:b::2
+#
+# A second bareudp device, made in "local", is in the netns "over", where it
+# carries 10.1.1.1 <-> 10.2.0.1
+#
+# PACKETS: the number of packets of a measure
+# STATES: the number of states of the churn test
+# ADDRS: the number of IPv6 addresses to add to the path
+
+# shellcheck disable=SC2154
+source lib.sh
+
+: "${PACKETS:=1000}"
+: "${STATES:=256}"
+: "${ADDRS:=0}"
+
+ALL_TESTS="
+	cache_test
+	xnet_test
+	path_test
+	churn_test
+"
+
+PORT=6635
+XNET_PORT=6636
+# A packet with a mark does not use the cache.
+MARK=1
+
+# A cached route is looked up once per CPU, in two tables for IPv6 without
+# policy rule: the local one and the main one.
+LOOKUPS_MAX=$((2 * $(nproc)))
+(( PACKETS > LOOKUPS_MAX )) || PACKETS=$((2 * LOOKUPS_MAX))
+
+LOCAL4=203.0.113.1
+LOCAL6=2001:db8:9::1
+REMOTE4=203.0.113.2
+REMOTE6=2001:db8:9::2
+
+TRACEFS=/sys/kernel/tracing
+TRACE=
+TRACING=
+TRACEFS_MOUNTED=
+
+## Helpers
+
+tunnel_ping()
+{
+	local ns=$1; shift
+
+	ip netns exec "$ns" ping -q -W 2 "$@" 10.2.0.1
+}
+
+# The time that ping reports, for a flood of PACKETS packets.
+flood_ms()
+{
+	local ns=$1; shift
+
+	tunnel_ping "$ns" -f -c "$PACKETS" "$@" |
+		sed -n 's/.* time \([0-9]*\)ms.*/\1/p'
+}
+
+tx_packets()
+{
+	local dev=$1; shift
+
+	ip netns exec "$local" cat "/sys/class/net/$dev/statistics/tx_packets"
+}
+
+# The FIB lookups of a tunnel for its remote.
+lookups()
+{
+	local remote=$1; shift
+	local port=$1; shift
+
+	grep -c -- "-> $remote/$port " "$TRACE/trace"
+}
+
+remote_of()
+{
+	local encap=$1; shift
+
+	if [[ $encap == ip ]]; then
+		echo "$REMOTE4"
+	else
+		echo "$REMOTE6"
+	fi
+}
+
+endpoint_routes()
+{
+	local path=$1; shift
+	local net4=192.0.2
+	local net6=2001:db8:a:
+
+	if [[ $path == b ]]; then
+		net4=198.51.100
+		net6=2001:db8:b:
+	fi
+
+	ip -n "$local" route replace "$REMOTE4" via "$net4.2"
+	ip -n "$local" -6 route replace "$REMOTE6" via "$net6:2"
+	ip -n "$remote" route replace "$LOCAL4" via "$net4.1"
+	ip -n "$remote" -6 route replace "$LOCAL6" via "$net6:1"
+}
+
+path_add()
+{
+	local path=$1; shift
+	local net4=$1; shift
+	local net6=$1; shift
+	local dev=veth_$path
+
+	ip link add "$dev" netns "$local" type veth \
+		peer name "$dev" netns "$remote" || return
+	ip -n "$local" addr add "$net4.1/30" dev "$dev"
+	ip -n "$local" addr add "$net6:1/64" dev "$dev" nodad
+	ip -n "$local" link set "$dev" up
+	ip -n "$remote" addr add "$net4.2/30" dev "$dev"
+	ip -n "$remote" addr add "$net6:2/64" dev "$dev" nodad
+	ip -n "$remote" link set "$dev" up
+}
+
+tunnel_routes()
+{
+	local encap=$1; shift
+
+	if [[ $encap == ip ]]; then
+		ip -n "$local" route replace 10.2.0.1 \
+			encap ip dst "$REMOTE4" dev bareudp0
+		ip -n "$remote" route replace 10.1.0.1 \
+			encap ip dst "$LOCAL4" dev bareudp0
+	else
+		ip -n "$local" route replace 10.2.0.1 \
+			encap ip6 dst "$REMOTE6" dev bareudp0
+		ip -n "$remote" route replace 10.1.0.1 \
+			encap ip6 dst "$LOCAL6" dev bareudp0
+	fi
+}
+
+trace_setup()
+{
+	local event
+
+	if [[ ! -d $TRACEFS/instances ]]; then
+		mount -t tracefs nodev "$TRACEFS" 2> /dev/null || return
+		TRACEFS_MOUNTED=yes
+	fi
+
+	TRACE=$(mktemp -d "$TRACEFS/instances/lwt_ip_dst_cache.XXXXXX") ||
+		return
+	echo $((PACKETS / 2 + 1)) > "$TRACE/buffer_size_kb" || return
+	for event in fib/fib_table_lookup fib6/fib6_table_lookup; do
+		echo "dport == $PORT || dport == $XNET_PORT" \
+			> "$TRACE/events/$event/filter" || return
+		echo 1 > "$TRACE/events/$event/enable" || return
+	done
+}
+
+## Setup
+
+bareudp_add()
+{
+	local ns=$1; shift
+	local dev=$1; shift
+	local port=$1; shift
+
+	if ! ip -n "$ns" link add "$dev" type bareudp dstport "$port" \
+			ethertype ip; then
+		echo "SKIP: no bareudp device (kernel or iproute2)"
+		return "$ksft_skip"
+	fi
+}
+
+setup()
+{
+	local ns
+	local i
+
+	setup_ns local remote over || return
+
+	for ns in "$local" "$remote" "$over"; do
+		ip netns exec "$ns" sysctl -wq net.ipv6.conf.all.accept_dad=0
+		ip netns exec "$ns" sysctl -wq \
+			net.ipv6.conf.default.accept_dad=0
+	done
+
+	path_add a 192.0.2 2001:db8:a: || return
+	path_add b 198.51.100 2001:db8:b: || return
+
+	ip -n "$local" addr add "$LOCAL4/32" dev lo
+	ip -n "$local" addr add "$LOCAL6/128" dev lo
+	ip -n "$remote" addr add "$REMOTE4/32" dev lo
+	ip -n "$remote" addr add "$REMOTE6/128" dev lo
+	endpoint_routes a
+
+	for ((i = 0; i < ADDRS; i++)); do
+		printf 'addr add 2001:db8:a:0:1::%x/64 dev veth_a nodad\n' "$i"
+	done | ip -n "$local" -batch -
+
+	bareudp_add "$local" bareudp0 "$PORT" || return
+	bareudp_add "$remote" bareudp0 "$PORT" || return
+	bareudp_add "$local" bareudp1 "$XNET_PORT" || return
+	bareudp_add "$remote" bareudp1 "$XNET_PORT" || return
+	ip -n "$local" link set bareudp1 netns "$over" || return
+
+	ip -n "$local" link set bareudp0 up
+	ip -n "$local" addr add 10.1.0.1/32 dev bareudp0
+	ip -n "$over" link set bareudp1 up
+	ip -n "$over" addr add 10.1.1.1/32 dev bareudp1
+	ip -n "$remote" link set bareudp0 up
+	ip -n "$remote" link set bareudp1 up
+	ip -n "$remote" addr add 10.2.0.1/32 dev bareudp0
+}
+
+cleanup()
+{
+	[[ -n $TRACE ]] && rmdir "$TRACE"
+	[[ -n $TRACEFS_MOUNTED ]] && umount "$TRACEFS"
+	cleanup_all_ns
+}
+
+## Tests
+
+cache_encap_test()
+{
+	local encap=$1; shift
+	local remote_addr
+	local cached_ms
+	local marked_ms
+	local cached
+	local marked
+
+	RET=0
+	remote_addr=$(remote_of "$encap")
+	tunnel_routes "$encap"
+
+	tunnel_ping "$local" -c 1 > /dev/null
+	check_err $? "no answer through the tunnel"
+
+	echo > "$TRACE/trace"
+	cached_ms=$(flood_ms "$local")
+	cached=$(lookups "$remote_addr" "$PORT")
+	echo > "$TRACE/trace"
+	marked_ms=$(flood_ms "$local" -m "$MARK")
+	marked=$(lookups "$remote_addr" "$PORT")
+
+	(( marked >= PACKETS ))
+	check_err $? "the FIB lookups of the tunnel are not traced"
+	(( cached <= LOOKUPS_MAX ))
+	check_err $? "the route to the remote is not cached"
+
+	log_test "encap $encap: the route to the remote is cached"
+	log_info "$PACKETS packets: $cached FIB lookups in $cached_ms ms, \
+$marked in $marked_ms ms without the cache"
+}
+
+cache_test()
+{
+	if [[ -z $TRACING ]]; then
+		log_test_skip "the route to the remote is cached" \
+			"no tracing of the FIB lookups (tracefs, fib events)"
+		return
+	fi
+
+	cache_encap_test ip
+	cache_encap_test ip6
+}
+
+xnet_test()
+{
+	local count
+
+	if [[ -z $TRACING ]]; then
+		log_test_skip "no route of another netns is cached" \
+			"no tracing of the FIB lookups (tracefs, fib events)"
+		return
+	fi
+
+	RET=0
+	ip -n "$over" route replace 10.2.0.1 \
+		encap ip6 dst "$REMOTE6" dev bareudp1
+	ip -n "$remote" route replace 10.1.1.1 \
+		encap ip6 dst "$LOCAL6" dev bareudp1
+
+	tunnel_ping "$over" -c 1 > /dev/null
+	check_err $? "no answer through the tunnel"
+
+	echo > "$TRACE/trace"
+	flood_ms "$over" > /dev/null
+	count=$(lookups "$REMOTE6" "$XNET_PORT")
+	(( count >= PACKETS ))
+	check_err $? "a state keeps a route of another netns"
+
+	log_test "encap ip6: no route of another netns is cached"
+}
+
+path_encap_test()
+{
+	local encap=$1; shift
+	local before
+
+	RET=0
+	tunnel_routes "$encap"
+
+	tunnel_ping "$local" -c 1 > /dev/null
+	check_err $? "no answer through the path a"
+
+	before=$(tx_packets veth_b)
+	endpoint_routes b
+	tunnel_ping "$local" -f -c "$PACKETS" > /dev/null
+	check_err $? "no answer once the route to the remote changed"
+	(( $(tx_packets veth_b) - before >= PACKETS ))
+	check_err $? "the packets do not follow the route to the remote"
+
+	endpoint_routes a
+	tunnel_ping "$local" -c 1 > /dev/null
+	check_err $? "no answer once the route is back on the path a"
+
+	log_test "encap $encap: the route to the remote changes"
+}
+
+path_test()
+{
+	path_encap_test ip
+	path_encap_test ip6
+}
+
+churn_routes()
+{
+	local cmd=$1; shift
+	local encap=$1; shift
+	local id=$1; shift
+	local i
+
+	for ((i = 0; i < STATES; i++)); do
+		echo "route $cmd 10.3.$((i / 256)).$((i % 256))" \
+			"encap $encap id $((id + i))" \
+			"dst $(remote_of "$encap") dev bareudp0"
+	done
+}
+
+churn_send()
+{
+	ip netns exec "$local" bash -c "
+		for ((i = 0; i < $STATES; i++)); do
+			echo > /dev/udp/10.3.\$((i / 256)).\$((i % 256))/9
+		done
+	" 2> /dev/null
+}
+
+churn_encap_test()
+{
+	local encap=$1; shift
+	local before
+
+	RET=0
+	tunnel_routes "$encap"
+
+	churn_routes add "$encap" 1 | ip -n "$local" -batch -
+	check_err $? "the states are not installed"
+	before=$(tx_packets veth_a)
+	churn_send
+	(( $(tx_packets veth_a) - before >= STATES ))
+	check_err $? "the states do not send"
+
+	churn_routes replace "$encap" $((STATES + 1)) |
+		ip -n "$local" -batch -
+	check_err $? "the states are not replaced"
+	churn_send
+
+	ip -n "$local" link del veth_a
+	path_add a 192.0.2 2001:db8:a:
+	endpoint_routes a
+	slowwait 5 tunnel_ping "$local" -c 1 > /dev/null
+	check_err $? "no answer once the path is back"
+	before=$(tx_packets veth_a)
+	churn_send
+	(( $(tx_packets veth_a) - before >= STATES ))
+	check_err $? "the states do not send once the path is back"
+
+	churn_routes del "$encap" $((STATES + 1)) | ip -n "$local" -batch -
+	check_err $? "the states are not deleted"
+
+	log_test "encap $encap: $STATES states replaced and deleted"
+}
+
+churn_test()
+{
+	churn_encap_test ip
+	churn_encap_test ip6
+}
+
+## Main
+
+require_command ping
+
+trap cleanup EXIT
+
+setup
+ret=$?
+if (( ret == ksft_skip )); then
+	exit "$ksft_skip"
+elif (( ret )); then
+	echo "FAIL: the setup of the test failed"
+	exit "$ksft_fail"
+fi
+
+trace_setup && TRACING=yes
+
+tests_run
+
+exit "$EXIT_STATUS"

-- 
2.43.0

