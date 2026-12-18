From: Jim Cromie <jim.cromie@gmail.com>
Date: Fri, 18 Dec 2026 11:04:26 -0700
Subject: [PATCH v4 5/7] tracing: Batch tracepoint updates across mass event
 enable/disable
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-tracepoint-batch-v4-5-332f72c47853@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797617063; l=8069;
 i=jim.cromie@gmail.com; s=20260203; h=from:subject:message-id;
 bh=62hni2RNo0iRzeLJuWIImq1VIUXz9iEeV8/LPeErMo0=;
 b=q46NF0Pi3ypZWSpjgV6uTBsuHbCQ14V5JoQKGZ25hjQETg1rm0hgRM9eYWKwb3WmrGPGwf2mu
 CyG000axLY+C1suyy1VbRwnCylBhdd5+jfJl1hztuLnNZOlqbjpO2eJ
X-Developer-Key: i=jim.cromie@gmail.com; a=ed25519;
 pk=C6E5ODlPQo7ZBynATXH9wg7K6HxP0pIXyf4s38Qw0XE=
X-Endpoint-Received: by B4 Relay for jim.cromie@gmail.com/20260203 with auth_id=958
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

__ftrace_set_clr_event_nolock() enables or disables matching trace
events one at a time, triggering separate static_call and jump_label
text-poke IPI sequences for every tracepoint event (hundreds to
thousands of events on "echo 1 > events/enable" or instance teardown).
tracing_sched_register() and tracing_sched_unregister() likewise
toggle three scheduler tracepoints sequentially.

Use tracepoint_batch while preserving the existing lock order
(event_mutex -> {sched_register_mutex | syscall_trace_lock} ->
tracepoints_mutex):

1. Batch tracing_sched_register() (explicit tracepoint_batch_begin/end()
   around its goto error paths) and tracing_sched_unregister() (via
   guard(tracepoint_batch)()) under sched_register_mutex.

2. Collect matching trace_event_reg() files in 256-entry chunks inside
   __ftrace_set_clr_event_nolock() (falling back to single-event
   updates if allocation fails), running cmdline/tgid recording
   refcounts and non-tracepoint event callbacks outside
   scoped_guard(tracepoint_batch) so tracepoints_mutex never nests
   above sched_register_mutex or syscall_trace_lock.

Signed-off-by: Jim Cromie <jim.cromie@gmail.com>
---
 kernel/trace/trace_events.c       | 153 +++++++++++++++++++++++++++++++++++++-
 kernel/trace/trace_sched_switch.c |  10 ++-
 2 files changed, 159 insertions(+), 4 deletions(-)

diff --git a/kernel/trace/trace_events.c b/kernel/trace/trace_events.c
index 394d7cde1a70..dc43a482dff7 100644
--- a/kernel/trace/trace_events.c
+++ b/kernel/trace/trace_events.c
@@ -943,6 +943,132 @@ static int ftrace_event_enable_disable(struct trace_event_file *file,
 	return __ftrace_event_enable_disable(file, enable, 0);
 }
 
+#define EVENT_TP_BATCH_SIZE 256
+
+static int ftrace_event_enable_disable_batch(struct trace_array *tr,
+					     struct trace_event_file **files,
+					     unsigned int nr, int enable)
+{
+	unsigned int i, nr_todo = 0;
+	int ret = 0, eret = 0;
+	bool soft_mode;
+
+	switch (enable) {
+	case 0:
+		for (i = 0; i < nr; i++) {
+			struct trace_event_file *file = files[i];
+			int disable;
+
+			soft_mode = atomic_read(&file->sm_ref) != 0;
+			disable = !soft_mode;
+			if (disable && test_bit(EVENT_FILE_FL_ENABLED_BIT, &file->flags)) {
+				clear_bit(EVENT_FILE_FL_ENABLED_BIT, &file->flags);
+				files[nr_todo++] = file;
+			}
+			if (soft_mode)
+				set_bit(EVENT_FILE_FL_SOFT_DISABLED_BIT, &file->flags);
+			else
+				clear_bit(EVENT_FILE_FL_SOFT_DISABLED_BIT, &file->flags);
+		}
+		if (!nr_todo)
+			break;
+
+		scoped_guard(tracepoint_batch) {
+			for (i = 0; i < nr_todo; i++) {
+				struct trace_event_file *file = files[i];
+				struct trace_event_call *call = file->event_call;
+
+				ret = call->class->reg(call, TRACE_REG_UNREGISTER, file);
+				WARN_ON_ONCE(ret);
+			}
+		}
+
+		for (i = 0; i < nr_todo; i++) {
+			struct trace_event_file *file = files[i];
+
+			if (test_bit(EVENT_FILE_FL_RECORDED_CMD_BIT, &file->flags)) {
+				tracing_stop_cmdline_record();
+				clear_bit(EVENT_FILE_FL_RECORDED_CMD_BIT, &file->flags);
+			}
+			if (test_bit(EVENT_FILE_FL_RECORDED_TGID_BIT, &file->flags)) {
+				tracing_stop_tgid_record();
+				clear_bit(EVENT_FILE_FL_RECORDED_TGID_BIT, &file->flags);
+			}
+		}
+		ret = 0;
+		break;
+
+	case 1: {
+		bool rec_cmd = tr->trace_flags & TRACE_ITER(RECORD_CMD);
+		bool rec_tgid = tr->trace_flags & TRACE_ITER(RECORD_TGID);
+
+		for (i = 0; i < nr; i++) {
+			struct trace_event_file *file = files[i];
+
+			clear_bit(EVENT_FILE_FL_SOFT_DISABLED_BIT, &file->flags);
+			if (!test_bit(EVENT_FILE_FL_ENABLED_BIT, &file->flags))
+				files[nr_todo++] = file;
+		}
+		if (!nr_todo)
+			break;
+
+		for (i = 0; i < nr_todo; i++) {
+			struct trace_event_file *file = files[i];
+
+			if (rec_cmd) {
+				tracing_start_cmdline_record();
+				set_bit(EVENT_FILE_FL_RECORDED_CMD_BIT, &file->flags);
+			}
+			if (rec_tgid) {
+				tracing_start_tgid_record();
+				set_bit(EVENT_FILE_FL_RECORDED_TGID_BIT, &file->flags);
+			}
+		}
+
+		scoped_guard(tracepoint_batch) {
+			for (i = 0; i < nr_todo; i++) {
+				struct trace_event_file *file = files[i];
+				struct trace_event_call *call = file->event_call;
+
+				ret = call->class->reg(call, TRACE_REG_REGISTER, file);
+				if (ret) {
+					pr_info("event trace: Could not enable event %s\n",
+						trace_event_name(call));
+					if (!eret)
+						eret = ret;
+					continue;
+				}
+				set_bit(EVENT_FILE_FL_ENABLED_BIT, &file->flags);
+				set_bit(EVENT_FILE_FL_WAS_ENABLED_BIT, &file->flags);
+			}
+		}
+
+		if (eret) {
+			for (i = 0; i < nr_todo; i++) {
+				struct trace_event_file *file = files[i];
+
+				if (test_bit(EVENT_FILE_FL_ENABLED_BIT, &file->flags))
+					continue;
+				if (rec_cmd) {
+					tracing_stop_cmdline_record();
+					clear_bit(EVENT_FILE_FL_RECORDED_CMD_BIT, &file->flags);
+				}
+				if (rec_tgid) {
+					tracing_stop_tgid_record();
+					clear_bit(EVENT_FILE_FL_RECORDED_TGID_BIT, &file->flags);
+				}
+			}
+			ret = eret;
+		} else {
+			ret = 0;
+		}
+		break;
+	}
+	}
+
+	return ret;
+}
+
 #ifdef CONFIG_MODULES
 struct event_mod_load {
 	struct list_head	list;
@@ -1371,12 +1497,16 @@ __ftrace_set_clr_event_nolock(struct trace_array *tr, const char *match,
 			      const char *mod, char *filter)
 {
 	struct trace_event_file *file;
+	struct trace_event_file **batch __free(kfree) = NULL;
 	struct trace_event_call *call;
 	char *module __free(kfree) = NULL;
 	const char *name;
+	unsigned int nr_batch = 0;
 	int ret = -EINVAL;
 	int eret = 0;
 
+	batch = kmalloc_array(EVENT_TP_BATCH_SIZE, sizeof(*batch), GFP_KERNEL);
+
 	if (mod) {
 		char *p;
 
@@ -1421,8 +1551,20 @@ __ftrace_set_clr_event_nolock(struct trace_array *tr, const char *match,
 		if (filter)
 			ret = apply_event_filter(file, filter);
 
-		if (!filter || !ret)
-			ret = ftrace_event_enable_disable(file, set);
+		if (!filter || !ret) {
+			if (batch && call->class->reg == trace_event_reg) {
+				batch[nr_batch++] = file;
+				if (nr_batch == EVENT_TP_BATCH_SIZE) {
+					ret = ftrace_event_enable_disable_batch(tr, batch,
+										nr_batch, set);
+					nr_batch = 0;
+				} else {
+					ret = 0;
+				}
+			} else {
+				ret = ftrace_event_enable_disable(file, set);
+			}
+		}
 
 		/*
 		 * Save the first error and return that. Some events
@@ -1435,6 +1577,13 @@ __ftrace_set_clr_event_nolock(struct trace_array *tr, const char *match,
 		ret = eret;
 	}
 
+	if (nr_batch) {
+		ret = ftrace_event_enable_disable_batch(tr, batch, nr_batch, set);
+		if (ret && !eret)
+			eret = ret;
+		ret = eret;
+	}
+
 	/*
 	 * If this is a module setting and nothing was found,
 	 * check if the module was loaded. If it wasn't cache it.
diff --git a/kernel/trace/trace_sched_switch.c b/kernel/trace/trace_sched_switch.c
index 1bd351c1fbfb..f0e57fce2fb7 100644
--- a/kernel/trace/trace_sched_switch.c
+++ b/kernel/trace/trace_sched_switch.c
@@ -53,11 +53,13 @@ static int tracing_sched_register(void)
 {
 	int ret;
 
+	tracepoint_batch_begin();
+
 	ret = register_trace_sched_wakeup(probe_sched_wakeup, NULL);
 	if (ret) {
 		pr_info("wakeup trace: Couldn't activate tracepoint"
 			" probe to kernel_sched_wakeup\n");
-		return ret;
+		goto out;
 	}
 
 	ret = register_trace_sched_wakeup_new(probe_sched_wakeup, NULL);
@@ -74,16 +76,20 @@ static int tracing_sched_register(void)
 		goto fail_deprobe_wake_new;
 	}
 
-	return ret;
+	goto out;
 fail_deprobe_wake_new:
 	unregister_trace_sched_wakeup_new(probe_sched_wakeup, NULL);
 fail_deprobe:
 	unregister_trace_sched_wakeup(probe_sched_wakeup, NULL);
+out:
+	tracepoint_batch_end();
 	return ret;
 }
 
 static void tracing_sched_unregister(void)
 {
+	guard(tracepoint_batch)();
+
 	unregister_trace_sched_switch(probe_sched_switch, NULL);
 	unregister_trace_sched_wakeup_new(probe_sched_wakeup, NULL);
 	unregister_trace_sched_wakeup(probe_sched_wakeup, NULL);

-- 
2.56.1

