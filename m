From: Vincent Jardin <vjardin@free.fr>
Date: Mon, 21 Dec 2026 23:37:55 +0100
Subject: [PATCH RFC net-next 2/2] selftests: net: test the GBP source of
 VXLAN devices
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-for-upstream-vxlan-gbp-src-v1-v1-2-66700760c020@free.fr>
References: <20261221-for-upstream-vxlan-gbp-src-v1-v1-0-66700760c020@free.fr>
In-Reply-To: <20261221-for-upstream-vxlan-gbp-src-v1-v1-0-66700760c020@free.fr>
To: Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>, 
 Shuah Khan <shuah@kernel.org>
Cc: netdev@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-kselftest@vger.kernel.org, Ido Schimmel <idosch@nvidia.com>, 
 Nikolay Aleksandrov <razor@blackwall.org>, 
 Matthieu Baerts <matttbe@kernel.org>, Vincent Jardin <vjardin@free.fr>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797892680; l=8302;
 i=vjardin@free.fr; s=20260525; h=from:subject:message-id;
 bh=pI7EXapbDap2koU2lcXvjklDkwhzkOzVUns3Lzi5ZkU=;
 b=HWHpJqQWg0JOyitw86cuiffVJFw3aYxOLLVMCbGBXDl+LGfwgR9kDsO7ZQcGUx0WqpJ+K0wJc
 G0PiD87OK3xAVh08RkE6hw51p9MLApoEHWkZjERjPcmCw0DHIKQcf71
X-Developer-Key: i=vjardin@free.fr; a=ed25519;
 pk=hppgLeFpGpKOi7LNwGEZ4jOYofJCoGd4Jf1ltAabiLw=
X-Endpoint-Received: by B4 Relay for vjardin@free.fr/20260525 with auth_id=871
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Test a VXLAN device in collect metadata mode whose routes provide the
tunnel metadata. With tc flower, the VXLAN peer counts the Group Policy
ID that it receives:
  - none by default
  - the mark, when the VXLAN device has "gbp_src mark"
  - none, for a packet without mark
  - the ID of the metadata, when the route has a VXLAN option

The test also checks that gbp_src needs GBP and collect metadata mode.
It is skipped when iproute2 or the kernel does not support gbp_src.

Signed-off-by: Vincent Jardin <vjardin@free.fr>
---
 tools/testing/selftests/net/Makefile              |   1 +
 tools/testing/selftests/net/test_vxlan_gbp_src.sh | 257 ++++++++++++++++++++++
 2 files changed, 258 insertions(+)

diff --git a/tools/testing/selftests/net/Makefile b/tools/testing/selftests/net/Makefile
index 5c9bec88f8cd..d9aed37312c5 100644
--- a/tools/testing/selftests/net/Makefile
+++ b/tools/testing/selftests/net/Makefile
@@ -118,6 +118,7 @@ TEST_PROGS := \
 	test_neigh.sh \
 	test_so_rcv.sh \
 	test_vxlan_fdb_changelink.sh \
+	test_vxlan_gbp_src.sh \
 	test_vxlan_mdb.sh \
 	test_vxlan_nh.sh \
 	test_vxlan_nolocalbypass.sh \
diff --git a/tools/testing/selftests/net/test_vxlan_gbp_src.sh b/tools/testing/selftests/net/test_vxlan_gbp_src.sh
new file mode 100755
index 000000000000..b8615a4316c8
--- /dev/null
+++ b/tools/testing/selftests/net/test_vxlan_gbp_src.sh
@@ -0,0 +1,257 @@
+#!/bin/bash
+# SPDX-License-Identifier: GPL-2.0
+#
+# Copyright (c) 2026 Vincent Jardin <vjardin@free.fr>, Free Mobile
+#
+# Check the Group Policy ID that a VXLAN device in metadata mode sends for
+# a packet whose tunnel metadata has no VXLAN option: none by default, or
+# the mark of the packet with "gbp_src mark".
+#
+# +---------------------------+        +---------------------------+
+# | ns1                       |        | ns2                       |
+# |   vx0: external gbp       |        |   vx0: external gbp       |
+# |   192.0.2.1 veth0 --------+--------+--- veth0 192.0.2.2        |
+# +---------------------------+        +---------------------------+
+#
+# checks: using tc flower, ns2 counts what vx0 receives: the group 100,
+# the group 200, and the rest.
+
+# shellcheck disable=SC2154 # variables assigned by setup_ns
+
+source lib.sh
+
+ALL_TESTS="
+	netlink_test
+	default_test
+	mark_test
+	unmarked_test
+	metadata_test
+"
+
+VNI=100
+MARK=100
+ROUTE_GBP=200
+
+# Both prefixes that ns1 forwards into the VXLAN tunnel:
+#  - the first one without group in its metadata
+#  - the second one with the group of ROUTE_GBP
+DST=198.51.100.1
+DST_GBP=203.0.113.1
+
+PREF_MARK=1
+PREF_ROUTE=2
+PREF_ANY=3
+
+# tc_packets PREF: the packets that the filter of PREF counted in ns2.
+# The handle of each filter is its preference.
+tc_packets()
+{
+	local pref=$1; shift
+
+	tc_rule_handle_stats_get "dev vx0 ingress" "$pref" .packets "-n $ns2"
+}
+
+# send COUNT MARK DESTINATION: nothing answers, the pings are only sent.
+send()
+{
+	local count=$1; shift
+	local mark=$1; shift
+	local dst=$1; shift
+
+	ip netns exec "$ns1" ping -q -c "$count" -i 0.01 -W 0.1 \
+		${mark:+-m "$mark"} "$dst" > /dev/null 2>&1
+}
+
+# received PREF BEFORE COUNT: the filter of PREF saw COUNT packets more.
+received()
+{
+	local pref=$1; shift
+	local before=$1; shift
+	local count=$1; shift
+	local now
+
+	now=$(tc_packets "$pref")
+	(( now - before == count ))
+}
+
+setup()
+{
+	setup_ns ns1 ns2 || return "$ksft_skip"
+
+	ip link add veth0 netns "$ns1" type veth peer name veth0 netns "$ns2"
+	ip -n "$ns1" link set veth0 up
+	ip -n "$ns2" link set veth0 up
+	ip -n "$ns1" addr add 192.0.2.1/24 dev veth0
+	ip -n "$ns2" addr add 192.0.2.2/24 dev veth0
+
+	ip -n "$ns1" link add vx0 type vxlan external gbp dstport 4789 \
+		local 192.0.2.1 || return 1
+	ip -n "$ns2" link add vx0 type vxlan external gbp dstport 4789 \
+		local 192.0.2.2 || return 1
+	ip -n "$ns1" link set vx0 arp off up
+	ip -n "$ns2" link set vx0 up
+
+	ip -n "$ns1" route add "$DST/32" encap ip id "$VNI" dst 192.0.2.2 \
+		dev vx0 || return 1
+	ip -n "$ns1" route add "$DST_GBP/32" encap ip id "$VNI" dst 192.0.2.2 \
+		vxlan_opts "$ROUTE_GBP" dev vx0 || return 1
+
+	tc -n "$ns2" qdisc add dev vx0 clsact
+	tc -n "$ns2" filter add dev vx0 ingress pref "$PREF_MARK" \
+		handle "$PREF_MARK" protocol ip \
+		flower enc_key_id "$VNI" vxlan_opts "$MARK/0xffff" \
+		action pass || return 1
+	tc -n "$ns2" filter add dev vx0 ingress pref "$PREF_ROUTE" \
+		handle "$PREF_ROUTE" protocol ip \
+		flower enc_key_id "$VNI" vxlan_opts "$ROUTE_GBP/0xffff" \
+		action pass || return 1
+	tc -n "$ns2" filter add dev vx0 ingress pref "$PREF_ANY" \
+		handle "$PREF_ANY" protocol ip \
+		flower enc_key_id "$VNI" action pass || return 1
+}
+
+cleanup()
+{
+	cleanup_all_ns
+}
+
+# gbp_src_set MODE: the gbp_src of vx0 in ns1, back to none after the test.
+gbp_src_set()
+{
+	local mode=$1; shift
+
+	ip -n "$ns1" link set vx0 type vxlan gbp_src "$mode" || return
+	defer ip -n "$ns1" link set vx0 type vxlan gbp_src none
+}
+
+netlink_test()
+{
+	RET=0
+
+	ip -n "$ns1" -d -j link show vx0 |
+		jq -e '.[0].linkinfo.info_data.gbp_src == "none"' > /dev/null
+	check_err $? "The default is not reported"
+
+	ip -n "$ns1" link add vx1 type vxlan external dstport 4790 \
+		gbp_src mark 2> /dev/null
+	check_fail $? "Accepted without gbp"
+
+	ip -n "$ns1" link add vx1 type vxlan id 1 gbp dstport 4790 \
+		gbp_src mark 2> /dev/null
+	check_fail $? "Accepted without external"
+
+	ip -n "$ns1" link add vx1 type vxlan external gbp dstport 4790 \
+		gbp_src mark
+	check_err $? "Refused with external and gbp"
+	ip -n "$ns1" -d -j link show vx1 |
+		jq -e '.[0].linkinfo.info_data.gbp_src == "mark"' > /dev/null
+	check_err $? "Not reported"
+	ip -n "$ns1" link del vx1 2> /dev/null
+
+	log_test "gbp_src: netlink"
+}
+
+default_test()
+{
+	local mark any
+
+	RET=0
+
+	mark=$(tc_packets "$PREF_MARK")
+	any=$(tc_packets "$PREF_ANY")
+	send 5 "$MARK" "$DST"
+	received "$PREF_MARK" "$mark" 0
+	check_err $? "The mark is sent as a group"
+	received "$PREF_ANY" "$any" 5
+	check_err $? "The packets are not received without group"
+
+	log_test "gbp_src none: a marked packet has no group"
+}
+
+mark_test()
+{
+	local mark
+
+	RET=0
+
+	gbp_src_set mark
+	check_err $? "Not changed"
+
+	mark=$(tc_packets "$PREF_MARK")
+	send 5 "$MARK" "$DST"
+	received "$PREF_MARK" "$mark" 5
+	check_err $? "The mark is not sent as the group"
+
+	log_test "gbp_src mark: the mark of a packet is its group"
+}
+
+unmarked_test()
+{
+	local mark any
+
+	RET=0
+
+	gbp_src_set mark
+	check_err $? "Not changed"
+
+	mark=$(tc_packets "$PREF_MARK")
+	any=$(tc_packets "$PREF_ANY")
+	send 5 "" "$DST"
+	received "$PREF_MARK" "$mark" 0
+	check_err $? "A packet without mark has the group"
+	received "$PREF_ANY" "$any" 5
+	check_err $? "The packets are not received without group"
+
+	log_test "gbp_src mark: a packet without mark has no group"
+}
+
+metadata_test()
+{
+	local mark route
+
+	RET=0
+
+	gbp_src_set mark
+	check_err $? "Not changed"
+
+	mark=$(tc_packets "$PREF_MARK")
+	route=$(tc_packets "$PREF_ROUTE")
+	send 5 "$MARK" "$DST_GBP"
+	received "$PREF_ROUTE" "$route" 5
+	check_err $? "The group of the metadata is not sent"
+	received "$PREF_MARK" "$mark" 0
+	check_err $? "The mark is sent instead of the group of the metadata"
+
+	log_test "gbp_src mark: the group of the metadata is preferred"
+}
+
+# Main
+
+require_command jq
+require_command tc
+
+if ! ip link help vxlan 2>&1 | grep -q gbp_src; then
+	echo "SKIP: iproute2 does not know the gbp_src option of vxlan"
+	exit "$ksft_skip"
+fi
+
+trap cleanup EXIT
+
+setup
+ret=$?
+if (( ret == ksft_skip )); then
+	exit "$ksft_skip"
+elif (( ret )); then
+	echo "SKIP: no vxlan with gbp, lwtunnel, clsact or flower in the kernel"
+	exit "$ksft_skip"
+fi
+
+if ! ip -n "$ns1" -d -j link show vx0 |
+	jq -e '.[0].linkinfo.info_data | has("gbp_src")' > /dev/null; then
+	echo "SKIP: the kernel does not know the gbp_src option of vxlan"
+	exit "$ksft_skip"
+fi
+
+tests_run
+
+exit "$EXIT_STATUS"

-- 
2.43.0

