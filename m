From: Jim Cromie <jim.cromie@gmail.com>
Date: Fri, 18 Dec 2026 11:04:27 -0700
Subject: [PATCH v4 6/7] tracing: Batch tracepoint updates in
 ftrace_clear_events()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-tracepoint-batch-v4-6-332f72c47853@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797617063; l=4622;
 i=jim.cromie@gmail.com; s=20260203; h=from:subject:message-id;
 bh=OVLaXHrkGJ0PJu4jNSAhetCkbU3dLhW0QYuLmFd6hz8=;
 b=026wuvG3VdAh5JDSLYREKRyfsMjzlPu5oIQiyvdMYYxhZqKv9ZuEop0+EgmSrvemOMxY/3ymG
 1QnTfaBnM0EBxv/qWXY24IH10Mk02MkwxVWDKPSWfBzmdgTV34qGSA5
X-Developer-Key: i=jim.cromie@gmail.com; a=ed25519;
 pk=C6E5ODlPQo7ZBynATXH9wg7K6HxP0pIXyf4s38Qw0XE=
X-Endpoint-Received: by B4 Relay for jim.cromie@gmail.com/20260203 with auth_id=958
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Truncating set_event (such as "echo > set_event") invokes
ftrace_clear_events() on open, which walks the trace array's event list
and disables every event one at a time. When many events are armed,
this triggers per-event static_call and jump_label text-poke IPIs
even though mass enable/disable via events/enable is already batched.

On a 4-CPU virtme-ng VM with 1,533 events enabled, truncating set_event
drops from 14,638 CAL IPIs (29,539 on master) to 413 CAL IPIs, and
ftracetest's toplevel-enable.tc drops from 63,477 to 6,553 CAL IPIs.

Move the 256-entry queue/flush/fallback logic out of
__ftrace_set_clr_event_nolock() into a shared ftrace_event_batch_add()
helper that filters no-ops and updates soft-disabled state before
queueing, and use it in ftrace_clear_events() with the batch array
allocated before taking event_mutex.

Signed-off-by: Jim Cromie <jim.cromie@gmail.com>
---
 kernel/trace/trace_events.c | 68 ++++++++++++++++++++++++++++++++-------------
 1 file changed, 48 insertions(+), 20 deletions(-)

diff --git a/kernel/trace/trace_events.c b/kernel/trace/trace_events.c
index dc43a482dff7..7f35e8d9bd2d 100644
--- a/kernel/trace/trace_events.c
+++ b/kernel/trace/trace_events.c
@@ -1069,6 +1069,42 @@ static int ftrace_event_enable_disable_batch(struct trace_array *tr,
 	return ret;
 }
 
+static int ftrace_event_batch_add(struct trace_array *tr,
+				  struct trace_event_file **batch,
+				  unsigned int *nr_batch,
+				  struct trace_event_file *file, int set)
+{
+	struct trace_event_call *call = file->event_call;
+
+	if (!batch || !call->class || call->class->reg != trace_event_reg)
+		return ftrace_event_enable_disable(file, set);
+
+	if (!set) {
+		bool soft_mode = atomic_read(&file->sm_ref) != 0;
+
+		if (soft_mode) {
+			set_bit(EVENT_FILE_FL_SOFT_DISABLED_BIT, &file->flags);
+			return 0;
+		}
+		clear_bit(EVENT_FILE_FL_SOFT_DISABLED_BIT, &file->flags);
+		if (!test_bit(EVENT_FILE_FL_ENABLED_BIT, &file->flags))
+			return 0;
+	} else {
+		clear_bit(EVENT_FILE_FL_SOFT_DISABLED_BIT, &file->flags);
+		if (test_bit(EVENT_FILE_FL_ENABLED_BIT, &file->flags))
+			return 0;
+	}
+
+	batch[(*nr_batch)++] = file;
+	if (*nr_batch == EVENT_TP_BATCH_SIZE) {
+		int ret = ftrace_event_enable_disable_batch(tr, batch,
+							    *nr_batch, set);
+		*nr_batch = 0;
+		return ret;
+	}
+	return 0;
+}
+
 #ifdef CONFIG_MODULES
 struct event_mod_load {
 	struct list_head	list;
@@ -1193,12 +1229,16 @@ static int cache_mod(struct trace_array *tr, const char *mod, int set,
 
 static void ftrace_clear_events(struct trace_array *tr)
 {
+	struct trace_event_file **batch __free(kfree) =
+		kmalloc_array(EVENT_TP_BATCH_SIZE, sizeof(*batch), GFP_KERNEL);
 	struct trace_event_file *file;
+	unsigned int nr_batch = 0;
 
 	mutex_lock(&event_mutex);
-	list_for_each_entry(file, &tr->events, list) {
-		ftrace_event_enable_disable(file, 0);
-	}
+	list_for_each_entry(file, &tr->events, list)
+		ftrace_event_batch_add(tr, batch, &nr_batch, file, 0);
+	if (nr_batch)
+		ftrace_event_enable_disable_batch(tr, batch, nr_batch, 0);
 	clear_mod_events(tr);
 	mutex_unlock(&event_mutex);
 }
@@ -1497,7 +1537,8 @@ __ftrace_set_clr_event_nolock(struct trace_array *tr, const char *match,
 			      const char *mod, char *filter)
 {
 	struct trace_event_file *file;
-	struct trace_event_file **batch __free(kfree) = NULL;
+	struct trace_event_file **batch __free(kfree) =
+		kmalloc_array(EVENT_TP_BATCH_SIZE, sizeof(*batch), GFP_KERNEL);
 	struct trace_event_call *call;
 	char *module __free(kfree) = NULL;
 	const char *name;
@@ -1505,8 +1546,6 @@ __ftrace_set_clr_event_nolock(struct trace_array *tr, const char *match,
 	int ret = -EINVAL;
 	int eret = 0;
 
-	batch = kmalloc_array(EVENT_TP_BATCH_SIZE, sizeof(*batch), GFP_KERNEL);
-
 	if (mod) {
 		char *p;
 
@@ -1551,20 +1590,9 @@ __ftrace_set_clr_event_nolock(struct trace_array *tr, const char *match,
 		if (filter)
 			ret = apply_event_filter(file, filter);
 
-		if (!filter || !ret) {
-			if (batch && call->class->reg == trace_event_reg) {
-				batch[nr_batch++] = file;
-				if (nr_batch == EVENT_TP_BATCH_SIZE) {
-					ret = ftrace_event_enable_disable_batch(tr, batch,
-										nr_batch, set);
-					nr_batch = 0;
-				} else {
-					ret = 0;
-				}
-			} else {
-				ret = ftrace_event_enable_disable(file, set);
-			}
-		}
+		if (!filter || !ret)
+			ret = ftrace_event_batch_add(tr, batch, &nr_batch,
+						     file, set);
 
 		/*
 		 * Save the first error and return that. Some events

-- 
2.56.1

