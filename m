From: "Gregory Price (Meta)" <gourry@gourry.net>
Date: Fri, 11 Dec 2026 02:05:48 -0500
Subject: [PATCH v7 62/65] selftests/dax: test private kmem devices and
 services
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-private-numa-nodes-v7-62-1be29f58c80f@gourry.net>
References: <20261211-private-numa-nodes-v7-0-1be29f58c80f@gourry.net>
In-Reply-To: <20261211-private-numa-nodes-v7-0-1be29f58c80f@gourry.net>
To: Yury Norov <yury.norov@gmail.com>, 
 Rasmus Villemoes <linux@rasmusvillemoes.dk>, 
 David Hildenbrand <david@kernel.org>, 
 "Liam R. Howlett" <liam@infradead.org>, Vlastimil Babka <vbabka@kernel.org>, 
 Mike Rapoport <rppt@kernel.org>, Michal Hocko <mhocko@suse.com>, 
 Andrew Morton <akpm@linux-foundation.org>, 
 Oscar Salvador <osalvador@suse.de>, Johannes Weiner <hannes@cmpxchg.org>, 
 Suren Baghdasaryan <surenb@google.com>, 
 Brendan Jackman <brendan.jackman@linux.dev>, Zi Yan <ziy@nvidia.com>, 
 Harry Yoo <harry@kernel.org>, Jonathan Corbet <corbet@lwn.net>, 
 Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 "Rafael J. Wysocki" <rafael@kernel.org>, Danilo Krummrich <dakr@kernel.org>, 
 Johan Hovold <johan@kernel.org>, Gregory Price <gourry@gourry.net>, 
 Joshua Hahn <joshua.hahnjy@gmail.com>, Rakie Kim <rakie.kim@sk.com>, 
 Ying Huang <ying.huang@linux.alibaba.com>, 
 Matthew Brost <matthew.brost@intel.com>, Byungchul Park <byungchul@sk.com>, 
 Alistair Popple <apopple@nvidia.com>, SJ Park <sj@kernel.org>, 
 Ingo Molnar <mingo@redhat.com>, Peter Zijlstra <peterz@infradead.org>, 
 Juri Lelli <juri.lelli@redhat.com>, 
 Vincent Guittot <vincent.guittot@linaro.org>, 
 Dietmar Eggemann <dietmar.eggemann@arm.com>, 
 Steven Rostedt <rostedt@goodmis.org>, Ben Segall <bsegall@google.com>, 
 Mel Gorman <mgorman@suse.de>, Valentin Schneider <vschneid@redhat.com>, 
 K Prateek Nayak <kprateek.nayak@amd.com>, Kees Cook <kees@kernel.org>, 
 Michal Hocko <mhocko@kernel.org>, Qi Zheng <qi.zheng@linux.dev>, 
 Shakeel Butt <shakeel.butt@linux.dev>, Kairui Song <kasong@tencent.com>, 
 Barry Song <baohua@kernel.org>, Axel Rasmussen <axelrasmussen@google.com>, 
 Yuanchu Xie <yuanchu@google.com>, Wei Xu <weixugc@google.com>, 
 Baoquan He <baoquan.he@linux.dev>, 
 Baolin Wang <baolin.wang@linux.alibaba.com>, 
 David Rientjes <rientjes@google.com>, Len Brown <lenb@kernel.org>, 
 Pavel Machek <pavel@kernel.org>, Nico Pache <nico.pache@linux.dev>, 
 Ryan Roberts <ryan.roberts@arm.com>, Dev Jain <dev.jain@arm.com>, 
 Lance Yang <lance.yang@linux.dev>, Usama Arif <usama.arif@linux.dev>, 
 Kiryl Shutsemau <kas@kernel.org>, Xu Xin <xu.xin@linux.dev>, 
 Chengming Zhou <chengming.zhou@linux.dev>, Lorenzo Stoakes <ljs@kernel.org>, 
 Pedro Falcato <pfalcato@suse.de>, Jann Horn <jannh@google.com>, 
 Chris Li <chrisl@kernel.org>, Kemeng Shi <shikemeng@huaweicloud.com>, 
 Nhat Pham <nphamcs@gmail.com>, Youngjun Park <youngjun.park@lge.com>, 
 "Matthew Wilcox (Oracle)" <willy@infradead.org>, Jan Kara <jack@suse.cz>, 
 Waiman Long <longman@redhat.com>, Ridong Chen <ridong.chen@linux.dev>, 
 Tejun Heo <tj@kernel.org>, 
 =?utf-8?q?Michal_Koutn=C3=BD?= <mkoutny@suse.com>, 
 Dave Chinner <david@fromorbit.com>, 
 Roman Gushchin <roman.gushchin@linux.dev>, 
 Muchun Song <muchun.song@linux.dev>, Dan Williams <djbw@kernel.org>, 
 Vishal Verma <vishal.l.verma@intel.com>, Dave Jiang <dave.jiang@intel.com>, 
 Alison Schofield <alison.schofield@intel.com>, 
 Shuah Khan <shuah@kernel.org>
Cc: linux-kernel@vger.kernel.org, linux-mm@kvack.org, 
 linux-cxl@vger.kernel.org, linux-doc@vger.kernel.org, 
 driver-core@lists.linux.dev, damon@lists.linux.dev, 
 linux-pm@vger.kernel.org, linux-fsdevel@vger.kernel.org, 
 cgroups@vger.kernel.org, nvdimm@lists.linux.dev, 
 linux-kselftest@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796972717; l=20095;
 i=gourry@gourry.net; s=20261120; h=from:subject:message-id;
 bh=ArfNvFi0oY7KXUkyVc39hmK1xWQuHrZALmC7DqaPPiQ=;
 b=mqTcPGyNBdGeuL0wt3uoPH4GFCtMkX8IPy6ZS+Ho0rfZtnwH9SjcBkNXMtDPFYnBSVXnlC6XT
 5xZ5ixGjRQlD8pQCZYGS1r/77eEvvpvdrJju2RsCK5hLdwn9uHZy+//
X-Developer-Key: i=gourry@gourry.net; a=ed25519;
 pk=BZWDlx4htkR5KcvGjGtSDfx1tM0E5dlyBR43FEhjWVc=
X-Endpoint-Received: by B4 Relay for gourry@gourry.net/20261120 with auth_id=1586
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Test dax/kmem private mode on a device-dax instance:
  - the private attribute across memory hotplug: private memory joins
    has_private_memory, the mode changes only while unplugged, and
    online common memory cannot become private. MemTotal grows when the
    device's memory is onlined common, not when it is onlined private.
  - services on the private node: kswapd and kcompactd run,
    nodeN/reclaim and nodeN/compact are accepted, and HugeTLB pool
    growth stays off the node. The per-node pool test first checks that
    the same device grows the pool in common mode, and skips otherwise.

The tests reconfigure a device, so they run only when DAX_KMEM_TEST_DEV
names one (daxX.Y), or is "auto" to pick a device already bound to kmem
whose memory is not online. Converting a device bound to another
driver, whose contents are lost, must be asked for by name.

The device's original configuration is restored on exit, and every
restore step is checked: if one fails, the record is kept so the exit
handler retries, and the failure is reported.

Memory auto-onlining is turned off for the whole run, before kmem is
loaded, and restored on exit. Otherwise a kmem probe can online the
device's memory into a kernel zone as common memory, where unmovable
allocations keep it from being unplugged to select private mode.

The tests skip without memory hot-remove, and assume exclusive use of
the machine and of the device.

Signed-off-by: Gregory Price (Meta) <gourry@gourry.net>
---
 tools/testing/selftests/dax/Makefile               |   3 +
 tools/testing/selftests/dax/config                 |   2 +
 tools/testing/selftests/dax/kmem_private.sh        | 120 +++++++++
 .../testing/selftests/dax/kmem_private_services.sh | 133 ++++++++++
 tools/testing/selftests/dax/private_node_common.sh | 292 +++++++++++++++++++++
 5 files changed, 550 insertions(+)

diff --git a/tools/testing/selftests/dax/Makefile b/tools/testing/selftests/dax/Makefile
index 25a4f3d73a5b..55d2ba0de8d9 100644
--- a/tools/testing/selftests/dax/Makefile
+++ b/tools/testing/selftests/dax/Makefile
@@ -2,5 +2,8 @@
 all:
 
 TEST_PROGS := dax-kmem-hotplug.sh
+TEST_PROGS += kmem_private.sh
+TEST_PROGS += kmem_private_services.sh
+TEST_FILES := private_node_common.sh
 
 include ../lib.mk
diff --git a/tools/testing/selftests/dax/config b/tools/testing/selftests/dax/config
index 4c9aaeb6ceb4..42853ed9e99f 100644
--- a/tools/testing/selftests/dax/config
+++ b/tools/testing/selftests/dax/config
@@ -2,3 +2,5 @@ CONFIG_DEV_DAX=m
 CONFIG_DEV_DAX_KMEM=m
 CONFIG_MEMORY_HOTPLUG=y
 CONFIG_MEMORY_HOTREMOVE=y
+CONFIG_NUMA=y
+CONFIG_COMPACTION=y
diff --git a/tools/testing/selftests/dax/kmem_private.sh b/tools/testing/selftests/dax/kmem_private.sh
new file mode 100755
index 000000000000..4917188a3e6a
--- /dev/null
+++ b/tools/testing/selftests/dax/kmem_private.sh
@@ -0,0 +1,120 @@
+#!/bin/bash
+# SPDX-License-Identifier: GPL-2.0
+#
+# Exercise the kmem "private" attribute across memory hotplug: when it may
+# change, and whether onlined memory joins has_private_memory or
+# has_common_memory.
+#
+# Needs root and DAX_KMEM_TEST_DEV=<daxX.Y|auto>, see private_node_common.sh.
+
+# shellcheck disable=SC1091
+DIR="$(dirname "$(readlink -f "$0")")"
+. "$DIR"/../kselftest/ktap_helpers.sh
+. "$DIR"/private_node_common.sh
+
+memtotal_kb()
+{
+	awk '/^MemTotal:/ { print $2 }' /proc/meminfo
+}
+
+node_memtotal_kb()
+{
+	awk '/MemTotal:/ { print $4 }' "$NODE_BASE/node$1/meminfo"
+}
+
+trap pn_cleanup EXIT
+pn_setup
+
+if ! echo unplugged > "$D/state" 2>/dev/null ||
+   pn_node_in "$PN" has_memory; then
+	ktap_exit_fail_msg "private memory cannot be unplugged"
+fi
+
+ktap_set_plan 9
+
+name="private mode can be selected while unplugged"
+if echo 0 > "$D/private" 2>/dev/null && echo 1 > "$D/private" 2>/dev/null &&
+   [ "$(cat "$D/private")" = 1 ]; then
+	ktap_test_pass "$name"
+else
+	ktap_test_fail "$name"
+fi
+
+name="invalid private setting is rejected"
+if ! echo invalid > "$D/private" 2>/dev/null &&
+   [ "$(cat "$D/private")" = 1 ]; then
+	ktap_test_pass "$name"
+else
+	ktap_test_fail "$name"
+fi
+
+mt_unplugged=$(memtotal_kb)
+name="private online publishes private memory"
+if echo online_movable > "$D/state" 2>/dev/null &&
+   pn_node_is_private "$PN" && ! pn_node_in "$PN" has_common_memory; then
+	ktap_test_pass "$name"
+else
+	ktap_test_fail "$name"
+fi
+mt_private=$(memtotal_kb)
+pn_total=$(node_memtotal_kb "$PN")
+
+# Writing the current value again is accepted.
+name="private mode cannot change while memory blocks exist"
+if ! echo 0 > "$D/private" 2>/dev/null &&
+   [ "$(cat "$D/private")" = 1 ] && echo 1 > "$D/private" 2>/dev/null; then
+	ktap_test_pass "$name"
+else
+	ktap_test_fail "$name"
+fi
+
+name="unplug removes the private node from memory lists"
+if echo unplugged > "$D/state" 2>/dev/null &&
+   ! pn_node_in "$PN" has_memory &&
+   ! pn_node_in "$PN" has_private_memory; then
+	ktap_test_pass "$name"
+else
+	ktap_test_fail "$name"
+fi
+
+name="common mode preserves normal kmem behavior"
+if echo 0 > "$D/private" 2>/dev/null &&
+   echo online_movable > "$D/state" 2>/dev/null &&
+   pn_node_in "$PN" has_common_memory; then
+	ktap_test_pass "$name"
+else
+	ktap_test_fail "$name"
+fi
+
+# The node's meminfo counts private memory; MemTotal grows only with common.
+mt_common=$(memtotal_kb)
+name="only common memory counts toward MemTotal"
+if [ "${pn_total:-0}" -gt 0 ] &&
+   [ $((mt_private - mt_unplugged)) -lt $((pn_total / 2)) ] &&
+   [ $((mt_common - mt_unplugged)) -gt $((pn_total / 2)) ]; then
+	ktap_test_pass "$name"
+else
+	ktap_print_msg "MemTotal unplugged/private/common: $mt_unplugged/$mt_private/$mt_common kB"
+	ktap_print_msg "node $PN MemTotal $pn_total kB"
+	ktap_test_fail "$name"
+fi
+
+name="online common memory cannot be reclassified as private"
+if ! echo 1 > "$D/private" 2>/dev/null &&
+   [ "$(cat "$D/private")" = 0 ]; then
+	ktap_test_pass "$name"
+else
+	ktap_test_fail "$name"
+fi
+
+name="private mode can be restored through an unplug cycle"
+if echo unplugged > "$D/state" 2>/dev/null &&
+   echo 1 > "$D/private" 2>/dev/null &&
+   echo online_movable > "$D/state" 2>/dev/null &&
+   pn_node_is_private "$PN"; then
+	ktap_test_pass "$name"
+else
+	ktap_test_fail "$name"
+fi
+
+ktap_finished
diff --git a/tools/testing/selftests/dax/kmem_private_services.sh b/tools/testing/selftests/dax/kmem_private_services.sh
new file mode 100755
index 000000000000..409963a2a98d
--- /dev/null
+++ b/tools/testing/selftests/dax/kmem_private_services.sh
@@ -0,0 +1,133 @@
+#!/bin/bash
+# SPDX-License-Identifier: GPL-2.0
+#
+# Check which MM services a private kmem node gets: no HugeTLB pool pages,
+# but kswapd, kcompactd and per-node compaction and reclaim.
+#
+# Needs root and DAX_KMEM_TEST_DEV=<daxX.Y|auto>, see private_node_common.sh.
+
+# shellcheck disable=SC1091
+DIR="$(dirname "$(readlink -f "$0")")"
+. "$DIR"/../kselftest/ktap_helpers.sh
+. "$DIR"/private_node_common.sh
+
+# Pool sizes to restore on exit, recorded before a pool is resized.
+pool_before=
+global_before=
+
+cleanup()
+{
+	[ -z "$pool_before" ] || echo "$pool_before" > "$pool" 2>/dev/null
+	[ -z "$global_before" ] || echo "$global_before" > "$global" 2>/dev/null
+	pn_cleanup
+}
+
+# Switch the device to private mode $1 and online it again.
+set_private()
+{
+	echo unplugged > "$D/state" 2>/dev/null &&
+		echo "$1" > "$D/private" 2>/dev/null &&
+		echo online_movable > "$D/state" 2>/dev/null
+}
+
+trap cleanup EXIT
+pn_setup
+
+ktap_set_plan 5
+
+# Use the default size: a gigantic page may not fit the device at all.
+hsize=$(awk '/^Hugepagesize:/ { print $2 }' /proc/meminfo)
+pool="$NODE_BASE/node$PN/hugepages/hugepages-${hsize}kB/nr_hugepages"
+global=/sys/kernel/mm/hugepages/hugepages-${hsize}kB/nr_hugepages
+name_node="per-node HugeTLB pool growth skips private memory"
+name_global="HugeTLB pool growth falls back to other nodes"
+if [ -z "$hsize" ] || [ ! -w "$pool" ] || [ ! -w "$global" ]; then
+	ktap_print_msg "HugeTLB pools unavailable"
+	ktap_test_skip "$name_node"
+	ktap_test_skip "$name_global"
+else
+	pool_before=$(cat "$pool")
+	global_before=$(cat "$global")
+
+	# Positive control: the same memory in common mode grows the pool.
+	control=
+	if set_private 0 && pn_node_in "$PN" has_common_memory &&
+	   echo $((pool_before + 8)) > "$pool" 2>/dev/null; then
+		control=$(cat "$pool")
+	fi
+	if ! echo "$pool_before" > "$pool" 2>/dev/null ||
+	   ! set_private 1 || ! pn_node_is_private "$PN"; then
+		ktap_exit_fail_msg "cannot restore private mode"
+	fi
+
+	if [ -z "$control" ] || [ "$control" -le "$pool_before" ]; then
+		ktap_print_msg "the device cannot grow the pool in common mode"
+		ktap_test_skip "$name_node"
+	else
+		echo $((pool_before + 8)) > "$pool" 2>/dev/null
+		after=$(cat "$pool")
+		echo "$pool_before" > "$pool" 2>/dev/null
+		if [ "$after" = "$pool_before" ]; then
+			ktap_test_pass "$name_node"
+		else
+			ktap_print_msg "private-node pool grew $pool_before->$after"
+			ktap_test_fail "$name_node"
+		fi
+	fi
+
+	echo $((global_before + 64)) > "$global" 2>/dev/null
+	gafter=$(cat "$global")
+	after=$(cat "$pool")
+	echo "$global_before" > "$global" 2>/dev/null
+	if [ "$gafter" -le "$global_before" ]; then
+		ktap_print_msg "HugeTLB pool could not grow on any node"
+		ktap_test_skip "$name_global"
+	elif [ "$after" = "$pool_before" ]; then
+		ktap_test_pass "$name_global"
+	else
+		ktap_print_msg "private-node pool grew $pool_before->$after"
+		ktap_test_fail "$name_global"
+	fi
+fi
+
+compact="$NODE_BASE/node$PN/compact"
+name="kswapd and kcompactd run for the private node"
+if ! pgrep -x "kswapd$PN" >/dev/null; then
+	ktap_print_msg "kswapd$PN is not running"
+	ktap_test_fail "$name"
+elif [ ! -e "$compact" ]; then
+	ktap_print_msg "kcompactd unavailable without compaction"
+	ktap_test_skip "$name"
+elif pgrep -x "kcompactd$PN" >/dev/null; then
+	ktap_test_pass "$name"
+else
+	ktap_print_msg "kcompactd$PN is not running"
+	ktap_test_fail "$name"
+fi
+
+name="private-node compaction is accepted"
+if [ ! -e "$compact" ]; then
+	ktap_print_msg "per-node compaction unavailable"
+	ktap_test_skip "$name"
+elif echo 1 > "$compact" 2>/dev/null; then
+	ktap_test_pass "$name"
+else
+	ktap_test_fail "$name"
+fi
+
+reclaim="$NODE_BASE/node$PN/reclaim"
+name="private-node reclaim is accepted"
+if [ ! -e "$reclaim" ]; then
+	ktap_print_msg "per-node reclaim unavailable"
+	ktap_test_skip "$name"
+elif err=$(export LC_ALL=C; echo 1M 2>&1 > "$reclaim"); then
+	ktap_test_pass "$name"
+elif [[ $err == *"Resource temporarily unavailable"* ]]; then
+	# An idle node may have nothing to reclaim.
+	ktap_test_pass "$name"
+else
+	ktap_print_msg "$err"
+	ktap_test_fail "$name"
+fi
+
+ktap_finished
diff --git a/tools/testing/selftests/dax/private_node_common.sh b/tools/testing/selftests/dax/private_node_common.sh
new file mode 100644
index 000000000000..b30ad9684872
--- /dev/null
+++ b/tools/testing/selftests/dax/private_node_common.sh
@@ -0,0 +1,292 @@
+# SPDX-License-Identifier: GPL-2.0
+# shellcheck shell=bash disable=SC2034
+# Helpers shared by the kmem_private*.sh selftests, sourced after
+# ../kselftest/ktap_helpers.sh.
+#
+# DAX_KMEM_TEST_DEV=<daxX.Y|auto> opts into reconfiguring a device-dax
+# instance as private kmem memory. "auto" only uses a device already bound
+# to kmem whose memory is not online. A named device is used whatever its
+# driver and state: a device bound to another driver, such as device_dax, is
+# handed to the page allocator and its contents are lost. Either is restored
+# on exit.
+#
+# The tests assume exclusive use of the machine and of the device: no other
+# test instance, and no other user of the device or of the system-wide
+# settings they change (memory auto-onlining, HugeTLB pools, cgroup
+# controllers).
+#
+# pn_setup() sets D to the sysfs directory of that device and PN to its node.
+# Scripts restore the system with pn_cleanup() on exit.
+
+DAX_BASE=/sys/bus/dax/devices
+NODE_BASE=/sys/devices/system/node
+MEM_BASE=/sys/devices/system/memory
+
+# Whether nodelist $1 (e.g. "0-2,4") contains node $2.
+pn_nodelist_has()
+{
+	local nid=$2 token low high
+
+	for token in ${1//,/ }; do
+		low=${token%-*}
+		high=${token#*-}
+		if [ "$nid" -ge "$low" ] 2>/dev/null &&
+		   [ "$nid" -le "$high" ] 2>/dev/null; then
+			return 0
+		fi
+	done
+	return 1
+}
+
+# Whether node $1 is in the node state list $2, e.g. has_memory.
+pn_node_in()
+{
+	[ -r "$NODE_BASE/$2" ] &&
+		pn_nodelist_has "$(cat "$NODE_BASE/$2")" "$1"
+}
+
+pn_node_is_private()
+{
+	pn_node_in "$1" has_private_memory
+}
+
+# Whether memory hot-remove is supported, which unplugging kmem memory needs.
+pn_hotremove_supported()
+{
+	local f
+
+	for f in "$MEM_BASE"/memory*/removable; do
+		[ "$(cat "$f" 2>/dev/null)" = 1 ]
+		return
+	done
+	return 1
+}
+
+# Turn memory auto-onlining off for the rest of the test, so that binding kmem
+# adds memory offline. pn_cleanup() restores the recorded policy.
+pn_auto_online_off()
+{
+	[ -z "${PN_AUTO_ONLINE:-}" ] || return 0
+	PN_AUTO_ONLINE=$(cat "$MEM_BASE/auto_online_blocks" 2>/dev/null) ||
+		return 1
+	if ! echo offline > "$MEM_BASE/auto_online_blocks" 2>/dev/null; then
+		PN_AUTO_ONLINE=
+		return 1
+	fi
+}
+
+pn_auto_online_restore()
+{
+	[ -n "${PN_AUTO_ONLINE:-}" ] || return 0
+	echo "$PN_AUTO_ONLINE" > "$MEM_BASE/auto_online_blocks" 2>/dev/null ||
+		return 1
+	PN_AUTO_ONLINE=
+}
+
+# Record the original configuration of device $1, bound to driver $2, for
+# pn_unbind_kmem_private().
+pn_record_kmem()
+{
+	# Binding the recorded device again keeps its original configuration.
+	[ "${PN_DEV:-}" != "$1" ] || return 0
+	PN_DEV=$1
+	PN_ORIG_DRIVER=$2
+	PN_ORIG_STATE=$(cat "$1/state" 2>/dev/null)
+	PN_ORIG_PRIVATE=$(cat "$1/private" 2>/dev/null)
+	PN_NEW_ID=
+}
+
+# Bind device $1 to kmem, adding an ID only if kmem does not match it yet.
+# The probe adds the device's memory offline, as pn_setup() turned
+# auto-onlining off: memory onlined as common may not unplug again to select
+# private mode.
+pn_kmem_bind()
+{
+	local name=$1
+
+	echo "$name" > /sys/bus/dax/drivers/kmem/bind 2>/dev/null && return 0
+	echo "$name" > /sys/bus/dax/drivers/kmem/new_id || return 1
+	PN_NEW_ID=1
+}
+
+# Move device $1 from driver $2 to kmem and online it as private memory on
+# node $3.
+pn_online_private()
+{
+	local dev=$1 driver=$2 nid=$3 name
+
+	name=$(basename "$dev")
+	if [ "$driver" = kmem ]; then
+		echo unplugged > "$dev/state" || return 1
+	elif [ -n "$driver" ]; then
+		echo "$name" > "/sys/bus/dax/drivers/$driver/unbind" || return 1
+	fi
+	# A private node holds the memory of this device only.
+	if pn_node_in "$nid" has_memory; then
+		return 1
+	fi
+	if [ "$driver" != kmem ]; then
+		pn_kmem_bind "$name" || return 1
+	fi
+	echo unplugged > "$dev/state" &&
+		echo 1 > "$dev/private" &&
+		echo online_movable > "$dev/state" &&
+		pn_node_is_private "$nid"
+}
+
+# Online device $1 as private kmem memory, or return 1 if it is unusable.
+pn_bind_kmem_private()
+{
+	local dev=$1 name driver nid state
+
+	name=$(basename "$dev")
+	nid=$(cat "$dev/target_node" 2>/dev/null) || return 1
+	driver=$(basename "$(readlink "$dev/driver" 2>/dev/null)" 2>/dev/null)
+	state=$(cat "$dev/state" 2>/dev/null)
+	# Converting any other device to kmem must be asked for by name.
+	if [ "$DAX_KMEM_TEST_DEV" = auto ] && [ "$driver" != kmem ]; then
+		return 1
+	fi
+	if [ "$driver" = kmem ] && [ "$state" != unplugged ] &&
+	   [ "$state" != offline ]; then
+		# Leave online kmem memory alone unless it is ours or was named.
+		if [ "$DAX_KMEM_TEST_DEV" = auto ] &&
+		   [ "${PN_DEV:-}" != "$dev" ]; then
+			return 1
+		fi
+		if [ "$(cat "$dev/private" 2>/dev/null)" = 1 ] &&
+		   pn_node_is_private "$nid"; then
+			pn_record_kmem "$dev" "$driver"
+			return 0
+		fi
+	elif pn_node_in "$nid" has_memory; then
+		return 1
+	fi
+
+	pn_record_kmem "$dev" "$driver"
+	if ! pn_online_private "$dev" "$driver" "$nid" 2>/dev/null; then
+		pn_unbind_kmem_private || ktap_print_msg "cannot restore $name"
+		return 1
+	fi
+}
+
+# Restore the device recorded by pn_bind_kmem_private(), if any. Every step
+# must succeed before the record is dropped; otherwise keep it, so that a
+# later call can retry, and fail.
+pn_unbind_kmem_private()
+{
+	local dev=${PN_DEV:-} name driver
+
+	[ -n "$dev" ] || return 0
+	name=$(basename "$dev")
+	driver=$(basename "$(readlink "$dev/driver" 2>/dev/null)" 2>/dev/null)
+	if [ "$driver" = kmem ]; then
+		echo unplugged > "$dev/state" 2>/dev/null || return 1
+		if [ -n "$PN_ORIG_PRIVATE" ] &&
+		   [ "$(cat "$dev/private" 2>/dev/null)" != "$PN_ORIG_PRIVATE" ]; then
+			echo "$PN_ORIG_PRIVATE" > "$dev/private" 2>/dev/null ||
+				return 1
+		fi
+	fi
+	if [ "$PN_ORIG_DRIVER" = kmem ]; then
+		case "$PN_ORIG_STATE" in
+		unplugged) ;;
+		offline)
+			# Probing with auto-onlining off adds the blocks offline.
+			if [ "$driver" = kmem ]; then
+				echo "$name" > /sys/bus/dax/drivers/kmem/unbind \
+					2>/dev/null || return 1
+			fi
+			echo "$name" > /sys/bus/dax/drivers/kmem/bind \
+				2>/dev/null || return 1
+			;;
+		*)
+			echo "$PN_ORIG_STATE" > "$dev/state" 2>/dev/null ||
+				return 1
+			;;
+		esac
+		PN_DEV=
+		return 0
+	fi
+	if [ "$driver" = kmem ]; then
+		echo "$name" > /sys/bus/dax/drivers/kmem/unbind 2>/dev/null ||
+			return 1
+	fi
+	if [ -n "$PN_NEW_ID" ]; then
+		echo "$name" > /sys/bus/dax/drivers/kmem/remove_id 2>/dev/null ||
+			return 1
+		PN_NEW_ID=
+	fi
+	if [ -n "$PN_ORIG_DRIVER" ] && [ ! -e "$dev/driver" ]; then
+		echo "$name" > "/sys/bus/dax/drivers/$PN_ORIG_DRIVER/bind" \
+			2>/dev/null || return 1
+	fi
+	PN_DEV=
+}
+
+# Restore the device and memory auto-onlining, for the EXIT trap.
+pn_cleanup()
+{
+	local rc=0
+
+	if ! pn_unbind_kmem_private; then
+		ktap_print_msg "cannot restore ${PN_DEV:-the device}"
+		rc=1
+	fi
+	pn_auto_online_restore || rc=1
+	return "$rc"
+}
+
+pn_skip()
+{
+	ktap_skip_all "$1"
+	exit "$KSFT_SKIP"
+}
+
+# An explicitly selected device must provision, auto may find none.
+pn_skip_or_fail()
+{
+	if [ "$DAX_KMEM_TEST_DEV" = auto ]; then
+		pn_skip "$1"
+	fi
+	ktap_exit_fail_msg "$1"
+}
+
+# Print the KTAP header, check the prerequisites and bind a private kmem
+# device, setting D and PN.
+pn_setup()
+{
+	local dev nid
+
+	ktap_print_header
+	[ "$(id -u)" = 0 ] || pn_skip "must be run as root"
+	[ -n "${DAX_KMEM_TEST_DEV:-}" ] ||
+		pn_skip "set DAX_KMEM_TEST_DEV=<daxX.Y|auto> to select a test device"
+	[ -e "$NODE_BASE/has_private_memory" ] ||
+		pn_skip "kernel lacks private memory nodes"
+	# kmem's private attribute needs memory hot-remove to change mode.
+	pn_hotremove_supported || pn_skip "kernel lacks memory hot-remove"
+	# Loading kmem probes matching devices: keep their memory offline.
+	pn_auto_online_off || pn_skip "cannot turn memory auto-onlining off"
+	modprobe -q kmem 2>/dev/null
+	[ -d /sys/bus/dax/drivers/kmem ] || pn_skip "dax kmem driver unavailable"
+
+	for dev in "$DAX_BASE"/dax*; do
+		if [ "$DAX_KMEM_TEST_DEV" != auto ] &&
+		   [ "$(basename "$dev")" != "$DAX_KMEM_TEST_DEV" ]; then
+			continue
+		fi
+		nid=$(cat "$dev/target_node" 2>/dev/null) || continue
+		[ "$nid" -ge 0 ] 2>/dev/null || continue
+		if ! pn_bind_kmem_private "$dev"; then
+			# Only one device can be recorded for restoring.
+			[ -z "${PN_DEV:-}" ] ||
+				ktap_exit_fail_msg "cannot restore $(basename "$dev")"
+			continue
+		fi
+		D=$dev
+		PN=$nid
+		return 0
+	done
+	pn_skip_or_fail "no private kmem device"
+}

-- 
2.56.1

