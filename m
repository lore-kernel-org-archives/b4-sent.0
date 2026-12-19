From: Gleb Pesin <dormancygrace@gmail.com>
Date: Sat, 19 Dec 2026 12:29:34 +0000
Subject: [PATCH RFC nf-next v4 2/2] selftests: netfilter: check source MAC
 changes on a bridged flow
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-mt7620-nf-flowtable-mac-submit-20261209-v4-2-2a13a3149ca8@gmail.com>
References: <20261219-mt7620-nf-flowtable-mac-submit-20261209-v4-0-2a13a3149ca8@gmail.com>
In-Reply-To: <20261219-mt7620-nf-flowtable-mac-submit-20261209-v4-0-2a13a3149ca8@gmail.com>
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
 Gleb Pesin <dormancygrace@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797683374; l=5083;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=EedS3mzKIVG64h6snGPM2X8bHB4Ki2lhRlCiGbTmYuM=;
 b=0/UK67egdLH5W3G8yzPQAAM8Ir0zFnuvmvDlhPpXIWRgKYs7aS8cabJiYugHeI8g5YfdhWWis
 D35cURpSc2BCEahXSrKq0xHg5rmqD+abhA4IJ6kOFVZ/EGTmFznuY9U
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

The old source address counter continues growing on the unpatched
kernel. It stops with the fix, while the new address counter grows.
Use the existing test script and avoid a conntrack userspace dependency.
OpenAI Codex (GPT-6) assisted with the test and QEMU runs.

Signed-off-by: Gleb Pesin <dormancygrace@gmail.com>
---
 .../selftests/net/netfilter/nft_flowtable.sh       | 128 +++++++++++++++++++++
 1 file changed, 128 insertions(+)

diff --git a/tools/testing/selftests/net/netfilter/nft_flowtable.sh b/tools/testing/selftests/net/netfilter/nft_flowtable.sh
index 449c518bd947..b062d735a480 100755
--- a/tools/testing/selftests/net/netfilter/nft_flowtable.sh
+++ b/tools/testing/selftests/net/netfilter/nft_flowtable.sh
@@ -29,6 +29,134 @@ log_netns=$(sysctl -n net.netfilter.nf_log_all_netns)
 checktool "nft --version" "run test without nft tool"
 checktool "socat -h" "run test without socat"
 
+# Both paths must use direct transmit. A cached dst in the opposite
+# direction could otherwise invalidate the flow on a route change.
+test_bridge_source_mac()
+(
+	set -e
+	local old=02:00:00:10:00:01
+	local new=02:00:00:10:00:02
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
+
+		ip link add "port$i" netns "$router" type veth peer name eth0 \
+			netns "$ns" || skip "cannot create veth pair"
+		ip -n "$ns" link set eth0 up
+		ip -n "$ns" addr add "10.0.$i.2/24" dev eth0
+		ip -n "$ns" route add default via "10.0.$i.1"
+		ip -n "$router" link add "br$i" address "$mac" type bridge ||
+			skip "cannot create bridge"
+		ip -n "$router" link set "port$i" master "br$i"
+		ip -n "$router" link set "port$i" up
+		ip -n "$router" addr add "10.0.$i.1/24" dev "br$i"
+		ip -n "$router" link set "br$i" up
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
+	ip -n "$router" link set br1 address "$new"
+	ip -n "$client" neigh replace 10.0.1.1 lladdr "$new" nud permanent dev eth0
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
+	echo "PASS: offloaded TCP flow uses the new bridge source MAC"
+)
+
+if [ "$#" -eq 0 ]; then
+	test_bridge_source_mac
+	rc=$?
+	if [ "$rc" -ne 0 ] && [ "$rc" -ne "$ksft_skip" ]; then
+		exit "$rc"
+	fi
+fi
+
 setup_ns ns1 ns2 nsr1 nsr2
 
 cleanup() {

-- 
2.53.0

