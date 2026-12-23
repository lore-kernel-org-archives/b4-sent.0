From: Gleb Pesin <dormancygrace@gmail.com>
Date: Wed, 23 Dec 2026 08:29:16 +0000
Subject: [PATCH RFC nf-next v5 2/2] selftests: netfilter: check source MAC
 changes on a bridged flow
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-mt7620-nf-flowtable-mac-submit-20261209-v5-2-e66747d525dc@gmail.com>
References: <20261223-mt7620-nf-flowtable-mac-submit-20261209-v5-0-e66747d525dc@gmail.com>
In-Reply-To: <20261223-mt7620-nf-flowtable-mac-submit-20261209-v5-0-e66747d525dc@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798014558; l=5978;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=sGxbb72SpMd1ncu9pySTbdyga7C6GtwuTBVYLcKxh88=;
 b=kZkR/W0jsVt4lrSrGIJWdjgWnnr6CWyOaHKlNAqr88+nUxqwoDxZJSiiLqQR4YGAkzTBnPJPi
 AnfP2t//2m1COtwIGdhZ8yBMCHBlvtGlr0qReiAW4iWrFwVuHInuMGJ
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the bridged source address regression to nft_flowtable.sh. Route a
TCP stream through two bridges and change one bridge address while the
connection is offloaded. Update the peer neighbour entry, then check
the Ethernet source address at the receiver and the forwarding counter
on the router. Both directions use direct transmit so a cached dst in
the opposite direction cannot conceal the bug.

Repeat the test with a VLAN upper on the bridge. The VLAN device
supplies the source address in this case.

The old source address counter continues growing on the unpatched
kernel. It stops with the fix, while the new address counter grows.
Use the existing test script and avoid a conntrack userspace dependency.
Record skip and failure status and let the remaining subtests run.
OpenAI Codex (GPT-6) assisted with the test and QEMU runs.

Signed-off-by: Gleb Pesin <dormancygrace@gmail.com>
---
 .../selftests/net/netfilter/nft_flowtable.sh       | 152 +++++++++++++++++++++
 1 file changed, 152 insertions(+)

diff --git a/tools/testing/selftests/net/netfilter/nft_flowtable.sh b/tools/testing/selftests/net/netfilter/nft_flowtable.sh
index 449c518bd947..9378254f4fd5 100755
--- a/tools/testing/selftests/net/netfilter/nft_flowtable.sh
+++ b/tools/testing/selftests/net/netfilter/nft_flowtable.sh
@@ -29,6 +29,158 @@ log_netns=$(sysctl -n net.netfilter.nf_log_all_netns)
 checktool "nft --version" "run test without nft tool"
 checktool "socat -h" "run test without socat"
 
+# Both paths must use direct transmit. A cached dst in the opposite
+# direction could otherwise invalidate the flow on a route change.
+test_bridge_source_mac()
+(
+	set -e
+	local client_dev=eth0 router_dev=br1
+	local vlan=$1
+	local old=02:00:00:10:00:01
+	local new=02:00:00:10:00:02
+
+	if [ "$vlan" = vlan ]; then
+		client_dev=vlan10
+		router_dev=br1.10
+	fi
+
+	local client="" server="" router=""
+	setup_ns client server router || exit $?
+	trap cleanup_all_ns EXIT
+
+	skip()
+	{
+		echo "SKIP: $*"
+		exit "$ksft_skip"
+	}
+
+	setup_link()
+	{
+		local ns=$1 i=$2 mac=$3
+		local upper=br$i bridge_mac=$3
+
+		ip link add "port$i" netns "$router" type veth peer name eth0 \
+			netns "$ns" || skip "cannot create veth pair"
+		ip -n "$ns" link set eth0 up
+		if [ "$vlan" = vlan ]; then
+			ip -n "$ns" link add link eth0 name vlan10 type vlan id 10 ||
+				skip "cannot create VLAN"
+			ip -n "$ns" link set vlan10 up
+			bridge_mac=02:00:00:30:00:0$i
+			upper=br$i.10
+		fi
+		ip -n "$ns" addr add "10.0.$i.2/24" dev "$client_dev"
+		ip -n "$ns" route add default via "10.0.$i.1"
+		ip -n "$router" link add "br$i" address "$bridge_mac" type bridge ||
+			skip "cannot create bridge"
+		ip -n "$router" link set "port$i" master "br$i"
+		ip -n "$router" link set "port$i" up
+		ip -n "$router" link set "br$i" up
+		if [ "$vlan" = vlan ]; then
+			ip -n "$router" link add link "br$i" name "$upper" \
+				address "$mac" type vlan id 10
+			ip -n "$router" link set "$upper" up
+		fi
+		ip -n "$router" addr add "10.0.$i.1/24" dev "$upper"
+	}
+
+	packets()
+	{
+		ip netns exec "$client" nft list counter ip test "$1" |
+			awk '/packets/ { print $2 }'
+	}
+
+	setup_link "$client" 1 "$old"
+	setup_link "$server" 2 02:00:00:20:00:01
+	ip netns exec "$router" sysctl -qw net.ipv4.ip_forward=1
+	ip netns exec "$client" ping -c 1 -W 2 10.0.2.2 >/dev/null
+
+	ip netns exec "$router" nft -f - <<-RULES || skip "cannot set up flowtable"
+	table ip test {
+		counter slow {}
+		flowtable ft {
+			hook ingress priority 0
+			devices = { port1, port2 }
+		}
+		chain transit {
+			type filter hook forward priority 0
+			meta l4proto tcp counter name slow flow add @ft
+		}
+	}
+	RULES
+
+	ip netns exec "$client" nft -f - <<-RULES || skip "cannot set up MAC counters"
+	table ip test {
+		counter before {}
+		counter after {}
+		chain input {
+			type filter hook input priority 0
+			tcp dport 12345 ether saddr $old counter name before
+			tcp dport 12345 ether saddr $new counter name after
+		}
+	}
+	RULES
+
+	ip netns exec "$client" socat -u TCP4-LISTEN:12345 OPEN:/dev/null &
+	wait_local_port_listen "$client" 12345 tcp
+	ip netns exec "$server" sh -c '
+		while printf "%4096s" x; do sleep 0.05; done
+	' | ip netns exec "$server" socat -u STDIN TCP4:10.0.1.2:12345 &
+
+	# shellcheck disable=SC2329 # called by the wait helper
+	slow_packets()
+	{
+		ip netns exec "$router" nft list counter ip test slow |
+			awk '/packets/ { print $2 }'
+	}
+
+	# A growing receiver counter with no new forwarded packets in the
+	# slow path demonstrates offload without relying on conntrack-tools.
+	# shellcheck disable=SC2329 # called by the wait helper
+	offloaded()
+	{
+		local start
+
+		start=$(slow_packets) || return 1
+		[ -n "$start" ] &&
+			slowwait_for_counter 2 5 packets "$1" >/dev/null &&
+			[ "$(slow_packets)" = "$start" ]
+	}
+
+	if ! slowwait 10 offloaded before; then
+		echo "FAIL: no offloaded traffic with the initial source MAC"
+		exit 1
+	fi
+
+	ip -n "$router" link set "$router_dev" address "$new"
+	ip -n "$client" neigh replace 10.0.1.1 lladdr "$new" nud permanent dev "$client_dev"
+
+	if ! slowwait 10 offloaded after; then
+		echo "FAIL: no offloaded traffic with the new source MAC"
+		exit 1
+	fi
+
+	last=$(packets before)
+	if ! slowwait_for_counter 5 5 packets after >/dev/null ||
+	   [ "$(packets before)" != "$last" ]; then
+		echo "FAIL: stale source MAC after flow replacement"
+		exit 1
+	fi
+	echo "PASS: offloaded TCP flow uses the new $router_dev source MAC"
+)
+
+if [ "$#" -eq 0 ]; then
+	for mode in bridge vlan; do
+		test_bridge_source_mac "$mode"
+		rc=$?
+		if [ "$rc" -eq "$ksft_skip" ]; then
+			[ "$ret" -eq 0 ] && ret=$rc
+		elif [ "$rc" -ne 0 ]; then
+			ret=$rc
+		fi
+	done
+fi
+
 setup_ns ns1 ns2 nsr1 nsr2
 
 cleanup() {

-- 
2.53.0

