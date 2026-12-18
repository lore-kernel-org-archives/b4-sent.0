From: Jim Cromie <jim.cromie@gmail.com>
Date: Fri, 18 Dec 2026 11:04:25 -0700
Subject: [PATCH v4 4/7] tracepoint: Add tracepoint_batch API
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-tracepoint-batch-v4-4-332f72c47853@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797617063; l=13549;
 i=jim.cromie@gmail.com; s=20260203; h=from:subject:message-id;
 bh=3RCzI/o8HYP3HY/TPWcpqGXoz8bMDzv1vPfWIH5009E=;
 b=7yAUl2Lpr9/i/Gy9ezv3WEm9qw6y8Bj1wNEK1vXZ6ByT6FIazaRlnHE5fmjn0LjbUE4tHZz8G
 C7jiHBsrI4uCuNOn4B1VCJzO2uwun9H5UFOZzN9O5Ia/d6KAYI9vqA7
X-Developer-Key: i=jim.cromie@gmail.com; a=ed25519;
 pk=C6E5ODlPQo7ZBynATXH9wg7K6HxP0pIXyf4s38Qw0XE=
X-Endpoint-Received: by B4 Relay for jim.cromie@gmail.com/20260203 with auth_id=958
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Enabling or disabling many tracepoints at once -- such as writing to
/sys/kernel/tracing/events/enable -- currently performs a separate
static_call update and static_branch update for every tracepoint,
sending multiple sets of cross-CPU text-poke IPIs per tracepoint.

Because static_call and jump_label require opposite ordering between
enable (patch static_call before enabling static_key) and disable
(disable static_key before resetting static_call and clearing tp->funcs),
batching must stage transitions at the tracepoint layer and flush each
text-patching layer in turn.

Add tracepoint_batch_begin/end() and DEFINE_LOCK_GUARD_0(
tracepoint_batch, ...):

1. Track tp_batch_owner under tracepoints_mutex (batches do not nest)
   with tracepoints_batch_lock/unlock() so tracepoint_probe_{register,
   unregister}() calls inside the guard stage TP_FUNC_{0,1,2}
   transitions in tp_batch_queue[256] while returning regfunc and
   allocation errors immediately.

2. Flush early on direction change (add vs remove), duplicate
   tracepoint revisit, or queue full so each flush has one clean
   enable or disable phase ordering without nesting static_call_mutex
   and jump_label_mutex.

3. On enable flush, run tp_rcu_cond_sync() once, batch all
   tracepoint_update_call() updates inside static_call_batch, publish
   tp->funcs, batch all static_branch_enable() updates inside
   static_key_batch, and release old probes. On disable flush, batch
   static_branch_disable() first, sync if needed for 2 -> 1
   transitions, batch tracepoint_update_call(), clear tp->funcs and
   record the RCU snapshot, and release old probes.

Signed-off-by: Jim Cromie <jim.cromie@gmail.com>
---
 include/linux/tracepoint.h |   8 ++
 kernel/tracepoint.c        | 267 ++++++++++++++++++++++++++++++++++++++++++---
 2 files changed, 258 insertions(+), 17 deletions(-)

diff --git a/include/linux/tracepoint.h b/include/linux/tracepoint.h
index e0d838c9ce93..4afdeab333d2 100644
--- a/include/linux/tracepoint.h
+++ b/include/linux/tracepoint.h
@@ -20,6 +20,7 @@
 #include <linux/rcupdate_trace.h>
 #include <linux/tracepoint-defs.h>
 #include <linux/static_call.h>
+#include <linux/cleanup.h>
 #include <linux/cfi.h>
 
 struct module;
@@ -139,6 +140,9 @@ static inline void call_tracepoint_unregister_syscall(struct rcu_head *rcu, rcu_
 {
 	call_rcu_tasks_trace(rcu, func);
 }
+
+void tracepoint_batch_begin(void);
+void tracepoint_batch_end(void);
 #else
 static inline void tracepoint_synchronize_unregister(void)
 { }
@@ -150,8 +154,12 @@ static inline void call_tracepoint_unregister_atomic(struct rcu_head *rcu, rcu_c
 {  }
 static inline void call_tracepoint_unregister_syscall(struct rcu_head *rcu, rcu_callback_t func)
 {  }
+static inline void tracepoint_batch_begin(void) { }
+static inline void tracepoint_batch_end(void) { }
 #endif
 
+DEFINE_LOCK_GUARD_0(tracepoint_batch, tracepoint_batch_begin(), tracepoint_batch_end())
+
 #ifdef CONFIG_HAVE_SYSCALL_TRACEPOINTS
 extern int syscall_regfunc(void);
 extern void syscall_unregfunc(void);
diff --git a/kernel/tracepoint.c b/kernel/tracepoint.c
index dffef52a807b..910f969cf25d 100644
--- a/kernel/tracepoint.c
+++ b/kernel/tracepoint.c
@@ -13,6 +13,7 @@
 #include <linux/slab.h>
 #include <linux/sched/signal.h>
 #include <linux/sched/task.h>
+#include <linux/cleanup.h>
 #include <linux/static_key.h>
 
 enum tp_func_state {
@@ -280,6 +281,210 @@ static void tracepoint_update_call(struct tracepoint *tp, struct tracepoint_func
 	__static_call_update(tp->static_call_key, tp->static_call_tramp, func);
 }
 
+#define TP_BATCH_SIZE 256
+
+enum tp_batch_dir {
+	TP_BATCH_NONE,
+	TP_BATCH_ADD,
+	TP_BATCH_REMOVE,
+};
+
+struct tp_batch_entry {
+	struct tracepoint *tp;
+	struct tracepoint_func *old;
+	struct tracepoint_func *new_funcs;
+	enum tp_func_state state;
+};
+
+static struct task_struct *tp_batch_owner;
+static enum tp_batch_dir tp_batch_dir;
+static struct tp_batch_entry tp_batch_queue[TP_BATCH_SIZE];
+static unsigned int tp_batch_nr;
+
+static void __tracepoint_batch_finish(void)
+{
+	bool has_func_0 = false, has_func_1 = false;
+	unsigned int i;
+
+	lockdep_assert_held(&tracepoints_mutex);
+
+	if (!tp_batch_nr) {
+		tp_batch_dir = TP_BATCH_NONE;
+		return;
+	}
+
+	if (tp_batch_dir == TP_BATCH_ADD) {
+		for (i = 0; i < tp_batch_nr; i++) {
+			if (tp_batch_queue[i].state == TP_FUNC_1) {
+				has_func_1 = true;
+				break;
+			}
+		}
+		if (has_func_1)
+			tp_rcu_cond_sync(TP_TRANSITION_SYNC_1_0_1);
+
+		scoped_guard(static_call_batch) {
+			for (i = 0; i < tp_batch_nr; i++)
+				tracepoint_update_call(tp_batch_queue[i].tp,
+						       tp_batch_queue[i].new_funcs);
+		}
+
+		for (i = 0; i < tp_batch_nr; i++) {
+			struct tp_batch_entry *e = &tp_batch_queue[i];
+
+			rcu_assign_pointer(e->tp->funcs, e->new_funcs);
+			if (e->state == TP_FUNC_2 && e->new_funcs[0].data != e->old[0].data)
+				tp_rcu_get_state(TP_TRANSITION_SYNC_N_2_1);
+		}
+
+		if (has_func_1) {
+			scoped_guard(static_key_batch) {
+				for (i = 0; i < tp_batch_nr; i++) {
+					if (tp_batch_queue[i].state == TP_FUNC_1)
+						static_branch_enable(&tp_batch_queue[i].tp->key);
+				}
+			}
+		}
+
+		for (i = 0; i < tp_batch_nr; i++)
+			release_probes(tp_batch_queue[i].tp, tp_batch_queue[i].old);
+	} else if (tp_batch_dir == TP_BATCH_REMOVE) {
+		for (i = 0; i < tp_batch_nr; i++) {
+			if (tp_batch_queue[i].state == TP_FUNC_0)
+				has_func_0 = true;
+			else if (tp_batch_queue[i].state == TP_FUNC_1)
+				has_func_1 = true;
+		}
+
+		if (has_func_0) {
+			scoped_guard(static_key_batch) {
+				for (i = 0; i < tp_batch_nr; i++) {
+					if (tp_batch_queue[i].state == TP_FUNC_0)
+						static_branch_disable(&tp_batch_queue[i].tp->key);
+				}
+			}
+		}
+
+		if (has_func_1)
+			tp_rcu_cond_sync(TP_TRANSITION_SYNC_N_2_1);
+
+		scoped_guard(static_call_batch) {
+			for (i = 0; i < tp_batch_nr; i++)
+				tracepoint_update_call(tp_batch_queue[i].tp,
+						       tp_batch_queue[i].new_funcs);
+		}
+
+		for (i = 0; i < tp_batch_nr; i++) {
+			if (tp_batch_queue[i].state == TP_FUNC_0)
+				rcu_assign_pointer(tp_batch_queue[i].tp->funcs, NULL);
+		}
+
+		if (has_func_0)
+			tp_rcu_get_state(TP_TRANSITION_SYNC_1_0_1);
+
+		for (i = 0; i < tp_batch_nr; i++)
+			release_probes(tp_batch_queue[i].tp, tp_batch_queue[i].old);
+	}
+
+	tp_batch_nr = 0;
+	tp_batch_dir = TP_BATCH_NONE;
+}
+
+static void tracepoint_batch_prepare(struct tracepoint *tp, enum tp_batch_dir dir)
+{
+	if (!tp_batch_nr)
+		return;
+
+	if (tp_batch_dir != dir || tp_batch_nr >= TP_BATCH_SIZE) {
+		__tracepoint_batch_finish();
+		return;
+	}
+
+	for (unsigned int i = 0; i < tp_batch_nr; i++) {
+		if (tp_batch_queue[i].tp == tp) {
+			__tracepoint_batch_finish();
+			return;
+		}
+	}
+}
+
+static void tracepoint_batch_queue_entry(struct tracepoint *tp,
+					 struct tracepoint_func *old,
+					 struct tracepoint_func *new_funcs,
+					 enum tp_func_state state,
+					 enum tp_batch_dir dir)
+{
+	tp_batch_dir = dir;
+	tp_batch_queue[tp_batch_nr++] = (struct tp_batch_entry){
+		.tp = tp,
+		.old = old,
+		.new_funcs = new_funcs,
+		.state = state,
+	};
+}
+
+/**
+ * tracepoint_batch_begin - Begin a tracepoint registration/unregistration batch
+ *
+ * Acquires @tracepoints_mutex and stages tracepoint_probe_register()/
+ * unregister() transitions until tracepoint_batch_end(). Batches do not nest.
+ *
+ * Locking: holds @tracepoints_mutex until tracepoint_batch_end(). Callers
+ * must not acquire locks ordered outside @tracepoints_mutex (such as
+ * syscall_trace_lock or mmap_lock) or nest inside static_key_batch.
+ *
+ * Visibility & lifetime: staged registrations/removals return 0 before
+ * updating tp->key or tp->funcs, and final probe removal keeps the probe live
+ * until flush or tracepoint_batch_end(); do not rely on static_key_enabled()
+ * or call tracepoint_synchronize_unregister() / free probe data mid-batch.
+ */
+void tracepoint_batch_begin(void)
+{
+	mutex_lock(&tracepoints_mutex);
+	WRITE_ONCE(tp_batch_owner, current);
+}
+
+/**
+ * tracepoint_batch_end - End a tracepoint batch and flush pending updates
+ *
+ * Flushes staged static_key and static_call updates before releasing
+ * @tracepoints_mutex.
+ */
+void tracepoint_batch_end(void)
+{
+	lockdep_assert_held(&tracepoints_mutex);
+	if (WARN_ON_ONCE(READ_ONCE(tp_batch_owner) != current))
+		return;
+
+	__tracepoint_batch_finish();
+	WRITE_ONCE(tp_batch_owner, NULL);
+	mutex_unlock(&tracepoints_mutex);
+}
+
+static void tracepoints_batch_lock(void)
+{
+	if (READ_ONCE(tp_batch_owner) == current) {
+		lockdep_assert_held(&tracepoints_mutex);
+		return;
+	}
+
+	mutex_lock(&tracepoints_mutex);
+}
+
+static void tracepoints_batch_unlock(void)
+{
+	if (READ_ONCE(tp_batch_owner) == current) {
+		lockdep_assert_held(&tracepoints_mutex);
+		return;
+	}
+
+	__tracepoint_batch_finish();
+	mutex_unlock(&tracepoints_mutex);
+}
+
+DEFINE_LOCK_GUARD_0(tracepoints_batch_lock, tracepoints_batch_lock(),
+		    tracepoints_batch_unlock())
+
 /*
  * Add the probe function to a tracepoint.
  */
@@ -288,8 +493,12 @@ static int tracepoint_add_func(struct tracepoint *tp,
 			       bool warn)
 {
 	struct tracepoint_func *old, *tp_funcs;
+	enum tp_func_state state;
 	int ret;
 
+	if (READ_ONCE(tp_batch_owner) == current)
+		tracepoint_batch_prepare(tp, TP_BATCH_ADD);
+
 	if (tp->ext && tp->ext->regfunc && !static_key_enabled(&tp->key)) {
 		ret = tp->ext->regfunc();
 		if (ret < 0)
@@ -306,13 +515,21 @@ static int tracepoint_add_func(struct tracepoint *tp,
 		return PTR_ERR(old);
 	}
 
+	state = nr_func_state(tp_funcs);
+	if (READ_ONCE(tp_batch_owner) == current &&
+	    (state == TP_FUNC_1 || state == TP_FUNC_2)) {
+		tracepoint_batch_queue_entry(tp, old, tp_funcs, state,
+					     TP_BATCH_ADD);
+		return 0;
+	}
+
 	/*
 	 * rcu_assign_pointer has as smp_store_release() which makes sure
 	 * that the new probe callbacks array is consistent before setting
 	 * a pointer to it.  This array is referenced by __DO_TRACE from
 	 * include/linux/tracepoint.h using rcu_dereference_sched().
 	 */
-	switch (nr_func_state(tp_funcs)) {
+	switch (state) {
 	case TP_FUNC_1:		/* 0->1 */
 		/*
 		 * Make sure new static func never uses old data after a
@@ -362,6 +579,10 @@ static int tracepoint_remove_func(struct tracepoint *tp,
 		struct tracepoint_func *func)
 {
 	struct tracepoint_func *old, *tp_funcs;
+	enum tp_func_state state;
+
+	if (READ_ONCE(tp_batch_owner) == current)
+		tracepoint_batch_prepare(tp, TP_BATCH_REMOVE);
 
 	tp_funcs = rcu_dereference_protected(tp->funcs,
 			lockdep_is_held(&tracepoints_mutex));
@@ -373,7 +594,28 @@ static int tracepoint_remove_func(struct tracepoint *tp,
 		/* Failed allocating new tp_funcs, replaced func with stub */
 		return 0;
 
-	switch (nr_func_state(tp_funcs)) {
+	state = nr_func_state(tp_funcs);
+	if (READ_ONCE(tp_batch_owner) == current) {
+		switch (state) {
+		case TP_FUNC_0:
+			if (tp->ext && tp->ext->unregfunc && static_key_enabled(&tp->key))
+				tp->ext->unregfunc();
+			tracepoint_batch_queue_entry(tp, old, tp_funcs,
+						     TP_FUNC_0, TP_BATCH_REMOVE);
+			return 0;
+		case TP_FUNC_1:
+			rcu_assign_pointer(tp->funcs, tp_funcs);
+			if (tp_funcs[0].data != old[0].data)
+				tp_rcu_get_state(TP_TRANSITION_SYNC_N_2_1);
+			tracepoint_batch_queue_entry(tp, old, tp_funcs,
+						     TP_FUNC_1, TP_BATCH_REMOVE);
+			return 0;
+		default:
+			break;
+		}
+	}
+
+	switch (state) {
 	case TP_FUNC_0:		/* 1->0 */
 		/* Removed last function */
 		if (tp->ext && tp->ext->unregfunc && static_key_enabled(&tp->key))
@@ -437,15 +679,12 @@ int tracepoint_probe_register_prio_may_exist(struct tracepoint *tp, void *probe,
 					     void *data, int prio)
 {
 	struct tracepoint_func tp_func;
-	int ret;
 
-	mutex_lock(&tracepoints_mutex);
+	guard(tracepoints_batch_lock)();
 	tp_func.func = probe;
 	tp_func.data = data;
 	tp_func.prio = prio;
-	ret = tracepoint_add_func(tp, &tp_func, prio, false);
-	mutex_unlock(&tracepoints_mutex);
-	return ret;
+	return tracepoint_add_func(tp, &tp_func, prio, false);
 }
 EXPORT_SYMBOL_GPL(tracepoint_probe_register_prio_may_exist);
 
@@ -466,15 +705,12 @@ int tracepoint_probe_register_prio(struct tracepoint *tp, void *probe,
 				   void *data, int prio)
 {
 	struct tracepoint_func tp_func;
-	int ret;
 
-	mutex_lock(&tracepoints_mutex);
+	guard(tracepoints_batch_lock)();
 	tp_func.func = probe;
 	tp_func.data = data;
 	tp_func.prio = prio;
-	ret = tracepoint_add_func(tp, &tp_func, prio, true);
-	mutex_unlock(&tracepoints_mutex);
-	return ret;
+	return tracepoint_add_func(tp, &tp_func, prio, true);
 }
 EXPORT_SYMBOL_GPL(tracepoint_probe_register_prio);
 
@@ -507,14 +743,11 @@ EXPORT_SYMBOL_GPL(tracepoint_probe_register);
 int tracepoint_probe_unregister(struct tracepoint *tp, void *probe, void *data)
 {
 	struct tracepoint_func tp_func;
-	int ret;
 
-	mutex_lock(&tracepoints_mutex);
+	guard(tracepoints_batch_lock)();
 	tp_func.func = probe;
 	tp_func.data = data;
-	ret = tracepoint_remove_func(tp, &tp_func);
-	mutex_unlock(&tracepoints_mutex);
-	return ret;
+	return tracepoint_remove_func(tp, &tp_func);
 }
 EXPORT_SYMBOL_GPL(tracepoint_probe_unregister);
 

-- 
2.56.1

