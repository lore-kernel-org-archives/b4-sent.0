From: Ramses de Norre <ramses@well-founded.dev>
Date: Thu, 10 Dec 2026 14:01:52 +0200
Subject: [PATCH net-next v4 2/2] selftests: bonding: test that the ARP
 monitor keeps UP slaves when it starts
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-bonding-arp-reseed-v4-2-9c4f41d83123@well-founded.dev>
References: <20261210-bonding-arp-reseed-v4-0-9c4f41d83123@well-founded.dev>
In-Reply-To: <20261210-bonding-arp-reseed-v4-0-9c4f41d83123@well-founded.dev>
To: Jay Vosburgh <jv@jvosburgh.net>, Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Jakub Kicinski <kuba@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>, Jiri Bohac <jbohac@suse.cz>, 
 Eric Dumazet <edumazet@kernel.org>, Willem de Bruijn <willemb@google.com>, 
 Simon Horman <horms@kernel.org>
Cc: netdev@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-kselftest@vger.kernel.org, Nikolay Aleksandrov <razor@blackwall.org>, 
 Hangbin Liu <hangbin.liu@linux.dev>, Shuah Khan <shuah@kernel.org>, 
 Ramses de Norre <ramses@well-founded.dev>, 
 Hangbin Liu <hangbin.liu@linux.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796904117; l=4667;
 i=ramses@well-founded.dev; s=20260817; h=from:subject:message-id;
 bh=kC2cOKc2bdBAP8UZdSsJ+1qCMuITM61pL2NaCbyrmeE=;
 b=dmgW+kiMgBjC16SixFe/er/ZVjgsrNHs37Ry4Hda3ZKBDihx9OwOEBpUTO44wGpotCE9c0rbi
 f2S6E0f9qdbC5RWFZen6KN71jRWxJfK14XKRmp/meB7WyysQXRG3DoJ
X-Developer-Key: i=ramses@well-founded.dev; a=ed25519;
 pk=1vBXHBVeJBMaC+2Zuonl0QQhEgGIQHERyF5RZNnrCmw=
X-Endpoint-Received: by B4 Relay for ramses@well-founded.dev/20260817 with auth_id=957
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Test both ways the ARP monitor can start after enslavement: bond up, and
arp_interval replacing miimon. Both fail without the previous patch.

Signed-off-by: Ramses de Norre <ramses@well-founded.dev>
Reviewed-by: Hangbin Liu <liuhangbin@kylinos.cn>
---
 .../testing/selftests/drivers/net/bonding/Makefile |   1 +
 .../drivers/net/bonding/bond_arp_monitor_start.sh  | 145 +++++++++++++++++++++
 2 files changed, 146 insertions(+)

diff --git a/tools/testing/selftests/drivers/net/bonding/Makefile b/tools/testing/selftests/drivers/net/bonding/Makefile
index 46d9fede59185..12276c942506e 100644
--- a/tools/testing/selftests/drivers/net/bonding/Makefile
+++ b/tools/testing/selftests/drivers/net/bonding/Makefile
@@ -6,6 +6,7 @@ TEST_PROGS := \
 	bond-break-lacpdu-tx.sh \
 	bond-eth-type-change.sh \
 	bond-lladdr-target.sh \
+	bond_arp_monitor_start.sh \
 	bond_ipsec_offload.sh \
 	bond_lacp_independent_control.sh \
 	bond_lacp_prio.sh \
diff --git a/tools/testing/selftests/drivers/net/bonding/bond_arp_monitor_start.sh b/tools/testing/selftests/drivers/net/bonding/bond_arp_monitor_start.sh
new file mode 100755
index 0000000000000..0676a3ff189f9
--- /dev/null
+++ b/tools/testing/selftests/drivers/net/bonding/bond_arp_monitor_start.sh
@@ -0,0 +1,145 @@
+#!/bin/bash
+# SPDX-License-Identifier: GPL-2.0
+#
+# Check that the ARP monitor keeps UP slaves up when it starts after they
+# were enslaved: on bond up, and when arp_interval replaces miimon.
+#
+#  +------------------------+
+#  |  bond0 192.0.2.1/24    |  h_ns
+#  |  eth0          eth1    |
+#  +---+-------------+------+
+#      |             |
+#  +---+-------------+------+
+#  |  sw0           sw1     |  sw_ns
+#  |  br0 192.0.2.254/24    |
+#  +------------------------+
+
+# shellcheck disable=SC2034,SC2329
+ALL_TESTS="
+	arp_monitor_start_on_open
+	arp_monitor_start_on_interval_set
+"
+lib_dir=$(dirname "$0")
+# shellcheck disable=SC1091
+source "$lib_dir"/../../../net/lib.sh
+
+require_command jq
+
+# Assigned by setup_ns.
+h_ns=""
+sw_ns=""
+
+ARP_INTERVAL=100
+# Longer than arp_missed_max intervals, so the enslave seeds are stale.
+ENSLAVE_WAIT=1
+MONITOR_WAIT=1
+
+setup_prepare()
+{
+	setup_ns h_ns sw_ns
+	defer cleanup_ns "$h_ns" "$sw_ns"
+
+	ip -n "$sw_ns" link add br0 type bridge
+	ip -n "$sw_ns" link set br0 up
+	ip -n "$sw_ns" addr add 192.0.2.254/24 dev br0
+
+	for i in 0 1; do
+		ip -n "$h_ns" link add "eth$i" type veth \
+			peer name "sw$i" netns "$sw_ns"
+		ip -n "$sw_ns" link set "sw$i" master br0
+		ip -n "$sw_ns" link set "sw$i" up
+	done
+}
+
+bond_create()
+{
+	ip -n "$h_ns" link add bond0 type bond mode active-backup \
+		primary eth0 primary_reselect failure \
+		arp_ip_target 192.0.2.254 "$@"
+	defer ip -n "$h_ns" link del bond0
+	ip -n "$h_ns" addr add 192.0.2.1/24 dev bond0
+}
+
+bond_enslave()
+{
+	ip -n "$h_ns" link set eth0 master bond0
+	ip -n "$h_ns" link set eth1 master bond0
+}
+
+active_slave_get()
+{
+	ip -n "$h_ns" -d -j link show bond0 | \
+		jq -r '.[].linkinfo.info_data.active_slave'
+}
+
+link_failures_get()
+{
+	local dev=$1; shift
+
+	ip -n "$h_ns" -d -j link show "$dev" | \
+		jq '.[].linkinfo.info_slave_data.link_failure_count'
+}
+
+active_slave_is()
+{
+	[[ $(active_slave_get) == "$1" ]]
+}
+
+slaves_check()
+{
+	local dev
+
+	slowwait 5 active_slave_is eth0
+	check_err $? "eth0 did not become the active slave"
+
+	sleep "$MONITOR_WAIT"
+
+	active_slave_is eth0
+	check_err $? "eth0 is no longer the active slave"
+	for dev in eth0 eth1; do
+		[[ $(link_failures_get "$dev") == 0 ]]
+		check_err $? "$dev went down when the ARP monitor started"
+	done
+}
+
+arp_monitor_start_on_open()
+{
+	RET=0
+
+	bond_create arp_interval "$ARP_INTERVAL" arp_validate all
+	bond_enslave
+	sleep "$ENSLAVE_WAIT"
+	ip -n "$h_ns" link set bond0 up
+
+	slaves_check
+
+	log_test "ARP monitor started by bringing the bond up"
+}
+
+arp_monitor_start_on_interval_set()
+{
+	RET=0
+
+	bond_create miimon 100
+	ip -n "$h_ns" link set bond0 up
+	bond_enslave
+	slowwait 5 active_slave_is eth0
+	check_err $? "eth0 did not become the active slave with miimon"
+	sleep "$ENSLAVE_WAIT"
+	# arp_validate and miimon cannot be set in one request.
+	ip -n "$h_ns" link set bond0 type bond arp_interval "$ARP_INTERVAL" \
+		arp_validate all
+	check_err $? "Failed to switch to the ARP monitor"
+
+	slaves_check
+
+	log_test "ARP monitor started by setting arp_interval"
+}
+
+trap defer_scopes_cleanup EXIT
+
+setup_prepare
+
+tests_run
+
+exit "$EXIT_STATUS"

-- 
2.56.1

