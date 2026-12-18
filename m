From: Jim Cromie <jim.cromie@gmail.com>
Date: Fri, 18 Dec 2026 11:04:28 -0700
Subject: [PATCH v4 7/7] selftests/ftrace: Add concurrent static_call and
 jump_label batch test
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-tracepoint-batch-v4-7-332f72c47853@gmail.com>
References: <20261218-tracepoint-batch-v4-0-332f72c47853@gmail.com>
In-Reply-To: <20261218-tracepoint-batch-v4-0-332f72c47853@gmail.com>
To: Peter Zijlstra <peterz@infradead.org>, 
 Josh Poimboeuf <jpoimboe@kernel.org>, Jason Baron <jbaron@akamai.com>, 
 Alice Ryhl <aliceryhl@google.com>, Steven Rostedt <rostedt@goodmis.org>, 
 Ard Biesheuvel <ardb@kernel.org>, Thomas Gleixner <tglx@kernel.org>, 
 Ingo Molnar <mingo@redhat.com>, Borislav Petkov <bp@alien8.de>, 
 Dave Hansen <dave.hansen@linux.intel.com>, x86@kernel.org, 
 "H. Peter Anvin" <hpa@zytor.com>, Masami Hiramatsu <mhiramat@kernel.org>, 
 Mathieu Desnoyers <mathieu.desnoyers@efficios.com>, 
 Shuah Khan <shuah@kernel.org>, Paul Walmsley <pjw@kernel.org>, 
 Palmer Dabbelt <palmer@dabbelt.com>, Albert Ou <aou@eecs.berkeley.edu>, 
 Alexandre Ghiti <alex@ghiti.fr>
Cc: linux-kernel@vger.kernel.org, linux-trace-kernel@vger.kernel.org, 
 linux-kselftest@vger.kernel.org, linux-riscv@lists.infradead.org, 
 Jim Cromie <jim.cromie@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797617063; l=4147;
 i=jim.cromie@gmail.com; s=20260203; h=from:subject:message-id;
 bh=gOO+sGoqA2K0b6JkwMwBNBSxkhHLjJybZURrLgKqqRk=;
 b=p2hTG70FEkJONPsUWFM24evDINM/VZaLOR9xC8n7DUv01tVsBb2/87cLZx2EIyPatIl2882mZ
 OJ2gBYWo2PyA7g6xIGncaieKGkJvdLeEngdFaa7iRtGt4cKKzaKKdlY
X-Developer-Key: i=jim.cromie@gmail.com; a=ed25519;
 pk=C6E5ODlPQo7ZBynATXH9wg7K6HxP0pIXyf4s38Qw0XE=
X-Endpoint-Received: by B4 Relay for jim.cromie@gmail.com/20260203 with auth_id=958
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add an ftrace selftest that concurrently toggles mass set_event
enable/clear (static_call_batch via tracepoint_batch) and
function_graph tracing (static_call_update) against dynamic_debug
pr_debug enabling/disabling (static_key_batch under jump_label_mutex),
then verifies set_event enable/clear counts, to catch cross-subsystem
races on x86 text patching.  Enable CONFIG_DYNAMIC_DEBUG=y in
tools/testing/selftests/ftrace/config so kselftest-merge kernels run
the test.

Signed-off-by: Jim Cromie <jim.cromie@gmail.com>
---
 tools/testing/selftests/ftrace/config              |   1 +
 .../ftrace/test.d/event/event-batch-race.tc        | 113 +++++++++++++++++++++
 2 files changed, 114 insertions(+)

diff --git a/tools/testing/selftests/ftrace/config b/tools/testing/selftests/ftrace/config
index 29f05f7c6e2c..a6f42664aba9 100644
--- a/tools/testing/selftests/ftrace/config
+++ b/tools/testing/selftests/ftrace/config
@@ -3,6 +3,7 @@ CONFIG_BOOTTIME_TRACING=y
 CONFIG_BPF_SYSCALL=y
 CONFIG_DEBUG_INFO_BTF=y
 CONFIG_DEBUG_INFO_DWARF4=y
+CONFIG_DYNAMIC_DEBUG=y
 CONFIG_EPROBE_EVENTS=y
 CONFIG_FPROBE=y
 CONFIG_FPROBE_EVENTS=y
diff --git a/tools/testing/selftests/ftrace/test.d/event/event-batch-race.tc b/tools/testing/selftests/ftrace/test.d/event/event-batch-race.tc
new file mode 100644
index 000000000000..7d5a315b3928
--- /dev/null
+++ b/tools/testing/selftests/ftrace/test.d/event/event-batch-race.tc
@@ -0,0 +1,113 @@
+#!/bin/sh
+# SPDX-License-Identifier: GPL-2.0
+# description: event tracing - concurrent static_call and jump_label batching
+# requires: set_event function_graph:tracer
+
+do_reset() {
+	reset_tracer || :
+	echo > set_event || :
+	clear_trace || :
+}
+
+fail() { #msg
+	echo "$1"
+	exit_fail
+}
+
+DD_CTL="/proc/dynamic_debug/control"
+if [ ! -w "$DD_CTL" ]; then
+	echo "$DD_CTL not writable"
+	exit_unsupported
+fi
+
+dd_prefix=
+for p in drivers/base/ drivers/acpi/ kernel/ fs/ net/; do
+	if awk -v pfx="$p" '!/^#/ && index($1, pfx) == 1 && $NF !~ /^class:/ { found=1; exit } END { exit !found }' "$DD_CTL"; then
+		dd_prefix=$p
+		break
+	fi
+done
+if [ -z "$dd_prefix" ]; then
+	dd_prefix=$(awk '!/^#/ && $NF !~ /^class:/ {
+		sub(/:.*/, "", $1); sub(/[^\/]+$/, "", $1); print $1; exit
+	}' "$DD_CTL")
+fi
+if [ -z "$dd_prefix" ]; then
+	echo "no dynamic_debug callsites"
+	exit_unsupported
+fi
+
+saved_dd=$(awk -v pfx="$dd_prefix" '
+	!/^#/ && index($1, pfx) == 1 && $3 ~ /p/ && $NF !~ /^class:/ {
+		print "file " $1 " +p"
+	}' "$DD_CTL")
+
+# Stress concurrent static_call_batch() (via set_event) and
+# static_call_update() (via function_graph) against jump_label
+# static_key_batch() (via dynamic_debug).
+cleanup() {
+	if [ -n "${pid_sc:-}" ]; then
+		kill "$pid_sc" 2>/dev/null || :
+		wait "$pid_sc" 2>/dev/null || :
+		pid_sc=
+	fi
+	if [ -n "${pid_dd:-}" ]; then
+		kill "$pid_dd" 2>/dev/null || :
+		wait "$pid_dd" 2>/dev/null || :
+		pid_dd=
+	fi
+	echo "file ${dd_prefix}* -p" > "$DD_CTL" 2>/dev/null || :
+	if [ -n "$saved_dd" ]; then
+		printf '%s\n' "$saved_dd" | while IFS= read -r q; do
+			echo "$q" > "$DD_CTL" 2>/dev/null || :
+		done
+	fi
+	do_reset
+}
+trap cleanup EXIT
+trap 'exit 1' INT TERM HUP
+
+(
+	i=0
+	while [ "$i" -lt 6 ]; do
+		echo '*:*' > set_event
+		echo > set_event
+		echo function_graph > current_tracer
+		echo nop > current_tracer
+		i=$((i + 1))
+	done
+) &
+pid_sc=$!
+
+(
+	i=0
+	while [ "$i" -lt 6 ]; do
+		echo "file ${dd_prefix}* +p" > "$DD_CTL"
+		echo "file ${dd_prefix}* -p" > "$DD_CTL"
+		i=$((i + 1))
+	done
+) &
+pid_dd=$!
+
+rc=0
+wait "$pid_sc" || rc=$?
+pid_sc=
+wait "$pid_dd" || rc=$?
+pid_dd=
+if [ "$rc" -ne 0 ]; then
+	fail "background worker failed ($rc)"
+fi
+
+# Verify mass event enable armed events and clear_events disarms them.
+echo '*:*' > set_event
+count=$(wc -l < set_event)
+if [ "$count" -eq 0 ]; then
+	fail "set_event empty after enable"
+fi
+echo > set_event
+count=$(wc -l < set_event)
+if [ "$count" -ne 0 ]; then
+	fail "set_event not empty after clear"
+fi
+
+exit 0

-- 
2.56.1

