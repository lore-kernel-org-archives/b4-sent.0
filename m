From: Vincent Jardin <vjardin@free.fr>
Date: Sun, 13 Dec 2026 21:32:29 +0100
Subject: [PATCH net 2/2] selftests: net: test tunnel metadata after the
 link netns of a device
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-vj_udp_tunnel6_md_cache_netns_v1-v1-2-99ce1c07e215@free.fr>
References: <20261213-vj_udp_tunnel6_md_cache_netns_v1-v1-0-99ce1c07e215@free.fr>
In-Reply-To: <20261213-vj_udp_tunnel6_md_cache_netns_v1-v1-0-99ce1c07e215@free.fr>
To: David Ahern <dsahern@kernel.org>, Ido Schimmel <idosch@nvidia.com>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>, 
 Shuah Khan <shuah@kernel.org>
Cc: linux-kernel@vger.kernel.org, netdev@vger.kernel.org, 
 linux-kselftest@vger.kernel.org, Vincent Jardin <vjardin@free.fr>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797193949; l=3526;
 i=vjardin@free.fr; s=20260525; h=from:subject:message-id;
 bh=jdFbd7W1sO96Kf5TxOxx0PDExqJ9AVntp89fq5m8ZfE=;
 b=nQCPHka9lVi33NiV9jEDkewucWaheQZbEzt/ro+osC0XZpgnG7b4vaV5cM03TbBFkJaRJRW29
 9uHkEzXV2VsBClEZQgIpitujlKP9E5dl6NQh5xqPmwawB457RGb9/Cz
X-Developer-Key: i=vjardin@free.fr; a=ed25519;
 pk=hppgLeFpGpKOi7LNwGEZ4jOYofJCoGd4Jf1ltAabiLw=
X-Endpoint-Received: by B4 Relay for vjardin@free.fr/20260525 with auth_id=871
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A bareudp device, made in a netns and moved to another, sends from the
first one; a tc tunnel_key action of the second gives it an IPv6 remote.
The first netns is deleted, more netns come and go until its struct net
is freed, then the action is deleted: only KASAN can report the bug.

Signed-off-by: Vincent Jardin <vjardin@free.fr>
---
 tools/testing/selftests/net/Makefile               |  1 +
 tools/testing/selftests/net/udp_tunnel_md_netns.sh | 86 ++++++++++++++++++++++
 2 files changed, 87 insertions(+)

diff --git a/tools/testing/selftests/net/Makefile b/tools/testing/selftests/net/Makefile
index 875ce0443814..57abc7182b4d 100644
--- a/tools/testing/selftests/net/Makefile
+++ b/tools/testing/selftests/net/Makefile
@@ -125,6 +125,7 @@ TEST_PROGS := \
 	tfo_passive.sh \
 	traceroute.sh \
 	txtimestamp.sh \
+	udp_tunnel_md_netns.sh \
 	udpgro.sh \
 	udpgro_bench.sh \
 	udpgro_frglist.sh \
diff --git a/tools/testing/selftests/net/udp_tunnel_md_netns.sh b/tools/testing/selftests/net/udp_tunnel_md_netns.sh
new file mode 100755
index 000000000000..f896df71afb9
--- /dev/null
+++ b/tools/testing/selftests/net/udp_tunnel_md_netns.sh
@@ -0,0 +1,86 @@
+#!/bin/bash
+# SPDX-License-Identifier: GPL-2.0
+# Copyright (c) 2026 Vincent Jardin <vjardin@free.fr>, Free Mobile
+#
+# A bareudp device that is made in the netns "under" and lives in the netns
+# "over" sends from "under". In "over", a tc tunnel_key action gives its
+# packets an IPv6 remote. "under" goes first, then the action: the tunnel
+# metadata of the action must not have kept a route of "under".
+
+# shellcheck disable=SC2154
+source lib.sh
+
+PORT=6635
+PACKETS=3
+ROUNDS=3
+
+tx_packets()
+{
+	ip netns exec "$over" cat /sys/class/net/bareudp0/statistics/tx_packets
+}
+
+setup()
+{
+	setup_ns under over || return
+
+	ip -n "$under" link add d0 type dummy
+	ip -n "$under" link set d0 up
+	ip -n "$under" addr add 2001:db8:1::1/64 dev d0 nodad
+
+	if ! ip -n "$under" link add bareudp0 type bareudp dstport "$PORT" \
+			ethertype ip; then
+		echo "SKIP: no bareudp device (kernel or iproute2)"
+		return "$ksft_skip"
+	fi
+	ip -n "$under" link set bareudp0 netns "$over" || return
+	ip -n "$over" link set bareudp0 up
+
+	ip -n "$over" link add t0 type dummy
+	ip -n "$over" link set t0 up
+	ip -n "$over" addr add 10.1.0.1/24 dev t0
+	tc -n "$over" qdisc add dev t0 clsact
+	tc -n "$over" filter add dev t0 egress protocol ip flower \
+		action tunnel_key set src_ip 2001:db8:1::1 \
+			dst_ip 2001:db8:1::2 id 1 \
+		action mirred egress redirect dev bareudp0
+}
+
+## Main
+
+require_command tc
+
+trap cleanup_all_ns EXIT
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
+RET=0
+
+ip netns exec "$over" ping -q -c "$PACKETS" -i 0.2 -W 1 10.1.0.2 > /dev/null
+(( $(tx_packets) >= PACKETS ))
+check_err $? "the tunnel does not send"
+
+cleanup_ns "$under"
+busywait "$BUSYWAIT_TIMEOUT" bash -c \
+	"! ip -n $over link show dev bareudp0 > /dev/null 2>&1"
+check_err $? "the device outlives its link netns"
+
+for ((i = 0; i < ROUNDS; i++)); do
+	setup_ns tmp || break
+	cleanup_ns "$tmp"
+	sleep 2
+done
+
+tc -n "$over" filter del dev t0 egress
+check_err $? "the action is not deleted"
+sleep 2
+
+log_test "Tunnel metadata of a tc action after the link netns of its device"
+
+exit "$EXIT_STATUS"

-- 
2.43.0

