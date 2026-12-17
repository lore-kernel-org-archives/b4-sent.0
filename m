From: Gleb Pesin <dormancygrace@gmail.com>
Date: Thu, 17 Dec 2026 18:04:15 +0000
Subject: [PATCH RFC nf-next v3 2/2] selftests: netfilter: check source MAC
 changes on a bridged flow
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-mt7620-nf-flowtable-mac-submit-20261209-v3-2-237b73b34876@gmail.com>
References: <20261217-mt7620-nf-flowtable-mac-submit-20261209-v3-0-237b73b34876@gmail.com>
In-Reply-To: <20261217-mt7620-nf-flowtable-mac-submit-20261209-v3-0-237b73b34876@gmail.com>
To: netfilter-devel@vger.kernel.org, 
 Pablo Neira Ayuso <pablo@netfilter.org>
Cc: Florian Westphal <fw@strlen.de>, Phil Sutter <phil@nwl.cc>, 
 coreteam@netfilter.org, "David S. Miller" <davem@davemloft.net>, 
 Eric Dumazet <edumazet@kernel.org>, Jakub Kicinski <kuba@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>, Simon Horman <horms@kernel.org>, 
 netdev@vger.kernel.org, Shuah Khan <shuah@kernel.org>, 
 linux-kselftest@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Florian Fainelli <florian.fainelli@broadcom.com>, 
 Gleb Pesin <dormancygrace@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797530658; l=4866;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=w8TEtTgjKi5BbfkIfppm5BHBKAoY4ey0wLmgxqfd1+k=;
 b=NvQpesC7WugFSLOkN2bRmLsQhvqy7ra6COr+x4WPfQVQEkjWU8EbpYgswrjXyQ6YvKssXUMFr
 kWRtQuOkmKkAH510WRUbXdJNppodKVIEFT5DIxFjDIDlbM3gWqGgdVD
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Route a TCP stream through two bridges and change one bridge address
while the connection is offloaded. Update the peer neighbour entry
to keep the return path working. Check the source MAC on packets at
the receiving endpoint and confirm the stream is still offloaded.

With direct transmit in both directions a stale cached address can
survive the route invalidation that would otherwise mask the bug.
The old address counter keeps advancing on the unpatched kernel.

Signed-off-by: Gleb Pesin <dormancygrace@gmail.com>
---
 tools/testing/selftests/net/netfilter/Makefile     |   1 +
 .../selftests/net/netfilter/nft_flowtable_mac.sh   | 117 +++++++++++++++++++++
 2 files changed, 118 insertions(+)

diff --git a/tools/testing/selftests/net/netfilter/Makefile b/tools/testing/selftests/net/netfilter/Makefile
index 1bc7f7a75f1e..540bde159282 100644
--- a/tools/testing/selftests/net/netfilter/Makefile
+++ b/tools/testing/selftests/net/netfilter/Makefile
@@ -29,6 +29,7 @@ TEST_PROGS := \
 	nft_conntrack_helper.sh \
 	nft_fib.sh \
 	nft_fib_nexthop.sh \
+	nft_flowtable_mac.sh \
 	nft_flowtable.sh \
 	nft_flowtable_udp.sh \
 	nft_interface_stress.sh \
diff --git a/tools/testing/selftests/net/netfilter/nft_flowtable_mac.sh b/tools/testing/selftests/net/netfilter/nft_flowtable_mac.sh
new file mode 100755
index 000000000000..b9599f14ef6a
--- /dev/null
+++ b/tools/testing/selftests/net/netfilter/nft_flowtable_mac.sh
@@ -0,0 +1,117 @@
+#!/bin/bash
+# SPDX-License-Identifier: GPL-2.0
+#
+# Both directions must use direct transmit. Otherwise a cached dst in
+# the opposite direction can invalidate the flow on a route change.
+#
+# ns1:eth0 --- port1/br1 --- router --- br2/port2 --- eth0:ns2
+
+source lib.sh
+
+checktool "nft --version" "run test without nft"
+checktool "socat -h" "run test without socat"
+checktool "conntrack -V" "run test without conntrack"
+
+old=02:00:00:10:00:01
+new=02:00:00:10:00:02
+
+setup_ns ns1 ns2 router || exit $?
+trap cleanup_all_ns EXIT
+
+skip()
+{
+	echo "SKIP: $*"
+	exit "$ksft_skip"
+}
+
+setup_link()
+{
+	local ns=$1 i=$2 mac=$3
+
+	ip link add "port$i" netns "$router" type veth peer name eth0 \
+		netns "$ns" || skip "cannot create veth pair"
+	ip -n "$ns" link set eth0 up
+	ip -n "$ns" addr add "10.0.$i.2/24" dev eth0
+	ip -n "$ns" route add default via "10.0.$i.1"
+	ip -n "$router" link add "br$i" address "$mac" type bridge ||
+		skip "cannot create bridge"
+	ip -n "$router" link set "port$i" master "br$i"
+	ip -n "$router" link set "port$i" up
+	ip -n "$router" addr add "10.0.$i.1/24" dev "br$i"
+	ip -n "$router" link set "br$i" up
+}
+
+offloaded()
+{
+	ip netns exec "$router" conntrack -L -p tcp --dport 12345 2>/dev/null |
+		grep -q '\[OFFLOAD\]'
+}
+
+packets()
+{
+	ip netns exec "$ns1" nft list counter ip test "$1" |
+		awk '/packets/ { print $2 }'
+}
+
+set -e
+setup_link "$ns1" 1 "$old"
+setup_link "$ns2" 2 02:00:00:20:00:01
+ip netns exec "$router" sysctl -qw net.ipv4.ip_forward=1
+ip netns exec "$ns1" ping -c 1 -W 2 10.0.2.2 >/dev/null
+
+ip netns exec "$router" conntrack -L -p tcp --dport 12345 >/dev/null 2>&1 ||
+	skip "cannot dump the conntrack table"
+
+ip netns exec "$router" nft -f - <<RULES || skip "cannot set up flowtable"
+table ip test {
+	flowtable ft {
+		hook ingress priority 0
+		devices = { port1, port2 }
+	}
+	chain transit {
+		type filter hook forward priority 0
+		meta l4proto tcp flow add @ft
+	}
+}
+RULES
+
+ip netns exec "$ns1" nft -f - <<RULES || skip "cannot set up MAC counters"
+table ip test {
+	counter before {}
+	counter after {}
+	chain input {
+		type filter hook input priority 0
+		tcp dport 12345 ether saddr $old counter name before
+		tcp dport 12345 ether saddr $new counter name after
+	}
+}
+RULES
+
+ip netns exec "$ns1" socat -u TCP4-LISTEN:12345 OPEN:/dev/null &
+wait_local_port_listen "$ns1" 12345 tcp
+ip netns exec "$ns2" sh -c '
+	while printf "%4096s" x; do sleep 0.05; done
+' | ip netns exec "$ns2" socat -u STDIN TCP4:10.0.1.2:12345 &
+
+if ! slowwait 5 offloaded ||
+   ! slowwait_for_counter 5 5 packets before >/dev/null; then
+	echo "FAIL: no offloaded traffic with the initial source MAC"
+	exit 1
+fi
+
+ip -n "$router" link set br1 address "$new"
+ip -n "$ns1" neigh replace 10.0.1.1 lladdr "$new" nud permanent dev eth0
+
+if ! slowwait_for_counter 5 5 packets after >/dev/null ||
+   ! slowwait 5 offloaded; then
+	echo "FAIL: no offloaded traffic with the new source MAC"
+	exit 1
+fi
+
+last=$(packets before)
+if ! slowwait_for_counter 5 5 packets after >/dev/null ||
+   [ "$(packets before)" != "$last" ]; then
+	echo "FAIL: stale source MAC after flow replacement"
+	exit 1
+fi
+echo "PASS: offloaded TCP flow uses the new bridge source MAC"

-- 
2.53.0

