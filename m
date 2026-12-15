From: Jim Cromie <jim.cromie@gmail.com>
Date: Tue, 15 Dec 2026 11:34:05 -0700
Subject: [PATCH RFC v2 6/6] selftests/ftrace: Add concurrent static_call
 and jump_label batch test
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-tracepoint-batch-v2-6-16398b5669ca@gmail.com>
References: <20261215-tracepoint-batch-v2-0-16398b5669ca@gmail.com>
In-Reply-To: <20261215-tracepoint-batch-v2-0-16398b5669ca@gmail.com>
To: Peter Zijlstra <peterz@infradead.org>, 
 Josh Poimboeuf <jpoimboe@kernel.org>, Jason Baron <jbaron@akamai.com>, 
 Alice Ryhl <aliceryhl@google.com>, Steven Rostedt <rostedt@goodmis.org>, 
 Ard Biesheuvel <ardb@kernel.org>, Thomas Gleixner <tglx@kernel.org>, 
 Ingo Molnar <mingo@redhat.com>, Borislav Petkov <bp@alien8.de>, 
 Dave Hansen <dave.hansen@linux.intel.com>, x86@kernel.org, 
 "H. Peter Anvin" <hpa@zytor.com>, Masami Hiramatsu <mhiramat@kernel.org>, 
 Mathieu Desnoyers <mathieu.desnoyers@efficios.com>, 
 Shuah Khan <shuah@kernel.org>
Cc: linux-kernel@vger.kernel.org, linux-trace-kernel@vger.kernel.org, 
 linux-kselftest@vger.kernel.org, Jim Cromie <jim.cromie@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797359651; l=2502;
 i=jim.cromie@gmail.com; s=20260203; h=from:subject:message-id;
 bh=SZTKar/rQQQQ5WBOw7fXiSBYRzsVDiGZbi/oA3t6f7Y=;
 b=NH0EDt5Scb3WXM0OCP/K1NUBXGhyhM8R/WWxHof5CeH5VQJ5f7npX3Cul6n8Q6gt8UAJQQjlq
 /jvkcVjjQxnAwDTSU+fmnJAses0wi8WF23NHCHW/K7B7gPpsfOT1eQF
X-Developer-Key: i=jim.cromie@gmail.com; a=ed25519;
 pk=C6E5ODlPQo7ZBynATXH9wg7K6HxP0pIXyf4s38Qw0XE=
X-Endpoint-Received: by B4 Relay for jim.cromie@gmail.com/20260203 with auth_id=958
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add an ftrace selftest that concurrently toggles function_graph tracing
(static_call_update() under static_call_mutex) against dynamic_debug
pr_debug enabling/disabling (static_key_batch under jump_label_mutex),
plus mass set_event enable and truncate, to catch cross-subsystem races
on x86 text patching.

Signed-off-by: Jim Cromie <jim.cromie@gmail.com>
---
 .../ftrace/test.d/event/event-batch-race.tc        | 78 ++++++++++++++++++++++
 1 file changed, 78 insertions(+)

diff --git a/tools/testing/selftests/ftrace/test.d/event/event-batch-race.tc b/tools/testing/selftests/ftrace/test.d/event/event-batch-race.tc
new file mode 100644
index 000000000000..ed9f4e2b6ce8
--- /dev/null
+++ b/tools/testing/selftests/ftrace/test.d/event/event-batch-race.tc
@@ -0,0 +1,78 @@
+#!/bin/sh
+# SPDX-License-Identifier: GPL-2.0
+# description: event tracing - concurrent static_call and jump_label batching
+# requires: set_event current_tracer available_tracers
+
+do_reset() {
+	echo nop > current_tracer
+	echo > set_event
+	clear_trace
+}
+
+fail() { #msg
+	echo "$1"
+	exit_fail
+}
+
+if ! grep -qw function_graph available_tracers; then
+	echo "function_graph tracer not available"
+	exit_unsupported
+fi
+
+DD_CTL="/proc/dynamic_debug/control"
+if [ ! -w "$DD_CTL" ]; then
+	echo "$DD_CTL not writable"
+	exit_unsupported
+fi
+
+# Stress concurrent static_call_update() (via function_graph) against
+# jump_label static_key_batch() (via dynamic_debug) on text_poke_array.
+cleanup() {
+	if [ -n "${pid_fg:-}" ]; then
+		kill "$pid_fg" 2>/dev/null || :
+		wait "$pid_fg" 2>/dev/null || :
+	fi
+	if [ -n "${pid_dd:-}" ]; then
+		kill "$pid_dd" 2>/dev/null || :
+		wait "$pid_dd" 2>/dev/null || :
+	fi
+	echo 'file drivers/acpi/* -p' > "$DD_CTL" 2>/dev/null || :
+	do_reset
+}
+trap cleanup EXIT
+
+(
+	i=0
+	while [ "$i" -lt 15 ]; do
+		echo function_graph > current_tracer
+		echo nop > current_tracer
+		i=$((i + 1))
+	done
+) &
+pid_fg=$!
+
+(
+	i=0
+	while [ "$i" -lt 6 ]; do
+		echo 'file drivers/acpi/* +p' > "$DD_CTL"
+		echo 'file drivers/acpi/* -p' > "$DD_CTL"
+		i=$((i + 1))
+	done
+) &
+pid_dd=$!
+
+wait "$pid_fg"
+pid_fg=
+wait "$pid_dd"
+pid_dd=
+
+# Also exercise sparse event enable/disable and clear_events batching.
+echo '*:*' > set_event
+echo > set_event
+
+count=$(cat set_event | wc -l)
+if [ "$count" -ne 0 ]; then
+	fail "set_event not empty after clear"
+fi
+
+exit 0

-- 
2.56.1

