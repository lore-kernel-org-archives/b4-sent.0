From: Jim Cromie <jim.cromie@gmail.com>
Date: Fri, 18 Dec 2026 11:04:24 -0700
Subject: [PATCH v4 3/7] static_call: Add static_call_batch API
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-tracepoint-batch-v4-3-332f72c47853@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797617063; l=14564;
 i=jim.cromie@gmail.com; s=20260203; h=from:subject:message-id;
 bh=ZjBjFAxlJEq8SWS1O3eagL9m0jOOTDoSoNODQYv9Nvs=;
 b=gWDjvdfDLAvw5XesfENDo+7Oy9QG86/DiXKda8mQjtKB4d9UC+b3KZ1hIH0v5vf7xlQ/H6w6S
 0SGXH3mIDXcBHZP9T0fCKzFE7gkQGXbFBCgdYs9++08GUu1TBjHpZNA
X-Developer-Key: i=jim.cromie@gmail.com; a=ed25519;
 pk=C6E5ODlPQo7ZBynATXH9wg7K6HxP0pIXyf4s38Qw0XE=
X-Endpoint-Received: by B4 Relay for jim.cromie@gmail.com/20260203 with auth_id=958
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Updating inline static calls currently flushes each trampoline and
callsite separately, and callers updating many static calls in a loop
(such as mass tracepoint registration) pay cross-CPU text-poke IPIs
on every callsite.

Add static_call_batch_begin/end() and DEFINE_LOCK_GUARD_0(
static_call_batch, ...) mirroring static_key_batch:

1. Track batch_owner under cpus_read_lock(), static_call_mutex, and
   text_mutex (when HAVE_STATIC_CALL_BATCH is enabled; batches do not
   nest), and add internal static_call_batch_lock() / unlock() helpers
   so __static_call_update() reuses the held batch lock and defers
   arch_static_call_transform_apply() until static_call_batch_end().

2. Track queued keys in static_call_queue[] after all
   static_call_transform_queue() calls (including !static_call_initialized)
   so mid-key overflows do not evict the key, and flush via
   static_call_flush_key() when revisiting an already-queued key in the
   same batch.

3. Convert static_call_init() and static_call_module_notify() to
   static_call_batch, skipping IPIs when no pokes were
   queued, skipping built-in __exit sites (!kernel_text_address(),
   with WARN_ONCE() on non-init sites) during post-boot
   static_call_force_reinit(), and adding test_static_call_batch_late()
   under CONFIG_STATIC_CALL_SELFTEST to exercise live batching and
   mid-key overflow+revert.

Signed-off-by: Jim Cromie <jim.cromie@gmail.com>
---
 include/linux/static_call.h |  11 ++
 kernel/static_call_inline.c | 303 ++++++++++++++++++++++++++++++++++++++++----
 2 files changed, 290 insertions(+), 24 deletions(-)

diff --git a/include/linux/static_call.h b/include/linux/static_call.h
index 2f8a83825e62..d0a1cbe8c4d4 100644
--- a/include/linux/static_call.h
+++ b/include/linux/static_call.h
@@ -133,6 +133,7 @@
 
 #include <linux/types.h>
 #include <linux/cpu.h>
+#include <linux/cleanup.h>
 #include <linux/static_call_types.h>
 
 #ifdef CONFIG_HAVE_STATIC_CALL
@@ -183,6 +184,8 @@ extern void __static_call_update(struct static_call_key *key, void *tramp, void
 bool arch_static_call_transform_queue(void *site, void *tramp, void *func, bool tail);
 void arch_static_call_transform_apply(void);
 #endif
+void static_call_batch_begin(void);
+void static_call_batch_end(void);
 extern int static_call_mod_init(struct module *mod);
 extern int static_call_text_reserved(void *start, void *end);
 
@@ -267,6 +270,9 @@ void __static_call_update(struct static_call_key *key, void *tramp, void *func)
 	cpus_read_unlock();
 }
 
+static inline void static_call_batch_begin(void) { }
+static inline void static_call_batch_end(void) { }
+
 static inline int static_call_text_reserved(void *start, void *end)
 {
 	return 0;
@@ -343,6 +349,9 @@ void __static_call_update(struct static_call_key *key, void *tramp, void *func)
 	WRITE_ONCE(key->func, func);
 }
 
+static inline void static_call_batch_begin(void) { }
+static inline void static_call_batch_end(void) { }
+
 static inline int static_call_text_reserved(void *start, void *end)
 {
 	return 0;
@@ -353,4 +362,6 @@ static inline int static_call_text_reserved(void *start, void *end)
 
 #endif /* CONFIG_HAVE_STATIC_CALL */
 
+DEFINE_LOCK_GUARD_0(static_call_batch, static_call_batch_begin(), static_call_batch_end())
+
 #endif /* _LINUX_STATIC_CALL_H */
diff --git a/kernel/static_call_inline.c b/kernel/static_call_inline.c
index 2b6a0d99cdbe..bf8dc80dfc83 100644
--- a/kernel/static_call_inline.c
+++ b/kernel/static_call_inline.c
@@ -8,6 +8,8 @@
 #include <linux/module.h>
 #include <linux/cpu.h>
 #include <linux/processor.h>
+#include <linux/sched.h>
+#include <linux/memory.h>
 #include <asm/sections.h>
 
 extern struct static_call_site __start_static_call_sites[],
@@ -41,6 +43,160 @@ static void static_call_unlock(void)
 	mutex_unlock(&static_call_mutex);
 }
 
+#ifndef HAVE_STATIC_CALL_BATCH
+static void __static_call_finish(void) { }
+static void static_call_flush_key(struct static_call_key *key) { }
+static void static_call_queue_key(struct static_call_key *key) { }
+
+static void static_call_text_lock(void) { }
+static void static_call_text_unlock(void) { }
+static void static_call_text_assert_held(void) { }
+
+static void static_call_transform_queue(void *site, void *tramp, void *func, bool tail)
+{
+	arch_static_call_transform(site, tramp, func, tail);
+}
+#else
+
+static void static_call_text_lock(void)
+{
+	mutex_lock(&text_mutex);
+}
+
+static void static_call_text_unlock(void)
+{
+	mutex_unlock(&text_mutex);
+}
+
+static void static_call_text_assert_held(void)
+{
+	lockdep_assert_held(&text_mutex);
+}
+
+#ifndef STATIC_CALL_BATCH_SIZE
+#define STATIC_CALL_BATCH_SIZE 256
+#endif
+
+static struct static_call_key *static_call_queue[STATIC_CALL_BATCH_SIZE];
+static unsigned int static_call_nr_queued;
+static bool static_call_pokes_queued;
+
+static void __static_call_finish(void)
+{
+	if (static_call_pokes_queued) {
+		arch_static_call_transform_apply();
+		static_call_pokes_queued = false;
+	}
+	static_call_nr_queued = 0;
+}
+
+static void static_call_flush_key(struct static_call_key *key)
+{
+	for (unsigned int i = 0; i < static_call_nr_queued; i++) {
+		if (static_call_queue[i] == key) {
+			__static_call_finish();
+			return;
+		}
+	}
+}
+
+static void static_call_queue_key(struct static_call_key *key)
+{
+	if (!static_call_pokes_queued)
+		return;
+	static_call_queue[static_call_nr_queued++] = key;
+	if (static_call_nr_queued >= STATIC_CALL_BATCH_SIZE)
+		__static_call_finish();
+}
+
+static void static_call_transform_queue(void *site, void *tramp, void *func, bool tail)
+{
+	if (!arch_static_call_transform_queue(site, tramp, func, tail)) {
+		/*
+		 * Queue is full: Apply the current queue and try again.
+		 */
+		static_call_pokes_queued = true;
+		__static_call_finish();
+		WARN_ON_ONCE(!arch_static_call_transform_queue(site, tramp, func, tail));
+	}
+	static_call_pokes_queued = true;
+}
+#endif
+
+static struct task_struct *batch_owner;
+
+/**
+ * static_call_batch_begin() - begin a static_call text-patching batch
+ *
+ * Acquires cpus_read_lock(), static_call_mutex, and text_mutex (when
+ * HAVE_STATIC_CALL_BATCH is enabled) so subsequent static_call_update()
+ * calls update key->func immediately while deferring callsite text-patching
+ * until static_call_batch_end() or a queue flush. Must be called from
+ * sleepable context without already holding cpus_read_lock(). Batches do
+ * not nest.
+ */
+void static_call_batch_begin(void)
+{
+	cpus_read_lock();
+	static_call_lock();
+	static_call_text_lock();
+	WRITE_ONCE(batch_owner, current);
+}
+
+/**
+ * static_call_batch_end() - flush queued static_call patches and end batch
+ *
+ * Flushes all deferred callsite patches via __static_call_finish() and
+ * releases text_mutex, static_call_mutex, and cpus_read_unlock().
+ */
+void static_call_batch_end(void)
+{
+	lockdep_assert_cpus_held();
+	lockdep_assert_held(&static_call_mutex);
+	static_call_text_assert_held();
+	if (WARN_ON_ONCE(READ_ONCE(batch_owner) != current))
+		return;
+
+	__static_call_finish();
+	WRITE_ONCE(batch_owner, NULL);
+	static_call_text_unlock();
+	static_call_unlock();
+	cpus_read_unlock();
+}
+
+static void static_call_batch_lock(void)
+{
+	if (READ_ONCE(batch_owner) == current) {
+		lockdep_assert_cpus_held();
+		lockdep_assert_held(&static_call_mutex);
+		static_call_text_assert_held();
+		return;
+	}
+
+	cpus_read_lock();
+	static_call_lock();
+	static_call_text_lock();
+}
+
+static void static_call_batch_unlock(void)
+{
+	if (READ_ONCE(batch_owner) == current) {
+		lockdep_assert_cpus_held();
+		lockdep_assert_held(&static_call_mutex);
+		static_call_text_assert_held();
+		return;
+	}
+
+	__static_call_finish();
+	static_call_text_unlock();
+	static_call_unlock();
+	cpus_read_unlock();
+}
+
+DEFINE_LOCK_GUARD_0(static_call_batch_lock,
+		    static_call_batch_lock(),
+		    static_call_batch_unlock())
+
 static inline void *static_call_addr(struct static_call_site *site)
 {
 	return (void *)((long)site->addr + (long)&site->addr);
@@ -136,22 +292,23 @@ void __static_call_update(struct static_call_key *key, void *tramp, void *func)
 	struct static_call_site *site, *stop;
 	struct static_call_mod *site_mod, first;
 
-	cpus_read_lock();
-	static_call_lock();
+	guard(static_call_batch_lock)();
 
 	if (key->func == func)
-		goto done;
+		return;
+
+	static_call_flush_key(key);
 
 	key->func = func;
 
-	arch_static_call_transform(NULL, tramp, func, false);
+	static_call_transform_queue(NULL, tramp, func, false);
 
 	/*
 	 * If uninitialized, we'll not update the callsites, but they still
 	 * point to the trampoline and we just patched that.
 	 */
 	if (WARN_ON_ONCE(!static_call_initialized))
-		goto done;
+		goto queue_key;
 
 	first = (struct static_call_mod){
 		.next = static_call_key_next(key),
@@ -206,14 +363,13 @@ void __static_call_update(struct static_call_key *key, void *tramp, void *func)
 				continue;
 			}
 
-			arch_static_call_transform(site_addr, tramp, func,
-						   static_call_is_tail(site));
+			static_call_transform_queue(site_addr, tramp, func,
+						    static_call_is_tail(site));
 		}
 	}
 
-done:
-	static_call_unlock();
-	cpus_read_unlock();
+queue_key:
+	static_call_queue_key(key);
 }
 EXPORT_SYMBOL_GPL(__static_call_update);
 
@@ -283,8 +439,22 @@ static int __static_call_init(struct module *mod,
 		}
 
 do_transform:
-		arch_static_call_transform(site_addr, NULL, key->func,
-				static_call_is_tail(site));
+		if (!mod && system_state > SYSTEM_BOOTING &&
+		    !kernel_text_address((unsigned long)site_addr)) {
+			/*
+			 * static_call_force_reinit() re-runs this after
+			 * SYSTEM_BOOTING. Skip built-in __exit sites (not
+			 * kernel_text_address(), never executed); see
+			 * __static_call_update().
+			 */
+			WARN_ONCE(!static_call_is_init(site),
+				  "can't patch static call site at %pS",
+				  site_addr);
+			continue;
+		}
+
+		static_call_transform_queue(site_addr, NULL, key->func,
+					    static_call_is_tail(site));
 	}
 
 	return 0;
@@ -445,8 +615,7 @@ static int static_call_module_notify(struct notifier_block *nb,
 	struct module *mod = data;
 	int ret = 0;
 
-	cpus_read_lock();
-	static_call_lock();
+	guard(static_call_batch)();
 
 	switch (val) {
 	case MODULE_STATE_COMING:
@@ -461,9 +630,6 @@ static int static_call_module_notify(struct notifier_block *nb,
 		break;
 	}
 
-	static_call_unlock();
-	cpus_read_unlock();
-
 	return notifier_from_errno(ret);
 }
 
@@ -500,12 +666,10 @@ int __init static_call_init(void)
 	if (static_call_initialized == 1)
 		return 0;
 
-	cpus_read_lock();
-	static_call_lock();
-	ret = __static_call_init(NULL, __start_static_call_sites,
-				 __stop_static_call_sites);
-	static_call_unlock();
-	cpus_read_unlock();
+	scoped_guard(static_call_batch) {
+		ret = __static_call_init(NULL, __start_static_call_sites,
+					 __stop_static_call_sites);
+	}
 
 	if (ret) {
 		pr_err("Failed to allocate memory for static_call!\n");
@@ -559,8 +723,99 @@ static int __init test_static_call_init(void)
               WARN_ON(static_call(sc_selftest)(scd->val) != scd->expect);
       }
 
-      return 0;
+	scoped_guard(static_call_batch) {
+		static_call_update(sc_selftest, func_b);
+		static_call_update(sc_selftest, func_a);
+		WARN_ON(static_call_query(sc_selftest) != func_a);
+	}
+	WARN_ON(static_call(sc_selftest)(2) != 3);
+
+	scoped_guard(static_call_batch)
+		static_call_update(sc_selftest, func_b);
+	WARN_ON(static_call(sc_selftest)(2) != 4);
+
+	scoped_guard(static_call_batch)
+		static_call_update(sc_selftest, func_a);
+	WARN_ON(static_call(sc_selftest)(2) != 3);
+
+	return 0;
 }
 early_initcall(test_static_call_init);
 
+DEFINE_STATIC_CALL(sc_selftest_fill, func_a);
+DEFINE_STATIC_CALL(sc_selftest_overflow, func_a);
+
+#define SC_CALL_1(key, sum)	((sum) += static_call(key)(2))
+#define SC_CALL_4(key, sum)	\
+	do { SC_CALL_1(key, sum); SC_CALL_1(key, sum); \
+	     SC_CALL_1(key, sum); SC_CALL_1(key, sum); } while (0)
+#define SC_CALL_16(key, sum)	\
+	do { SC_CALL_4(key, sum); SC_CALL_4(key, sum); \
+	     SC_CALL_4(key, sum); SC_CALL_4(key, sum); } while (0)
+#define SC_CALL_64(key, sum)	\
+	do { SC_CALL_16(key, sum); SC_CALL_16(key, sum); \
+	     SC_CALL_16(key, sum); SC_CALL_16(key, sum); } while (0)
+
+static noinline int test_sc_fill_sum(void)
+{
+	int sum = 0;
+
+	/* 232 sites to pre-fill text_poke_array near TEXT_POKE_ARRAY_MAX (256) */
+	SC_CALL_64(sc_selftest_fill, sum);
+	SC_CALL_64(sc_selftest_fill, sum);
+	SC_CALL_64(sc_selftest_fill, sum);
+	SC_CALL_16(sc_selftest_fill, sum);
+	SC_CALL_16(sc_selftest_fill, sum);
+	SC_CALL_4(sc_selftest_fill, sum);
+	SC_CALL_4(sc_selftest_fill, sum);
+	return sum;
+}
+
+static noinline int test_sc_overflow_sum(void)
+{
+	int sum = 0;
+
+	/*
+	 * 40 sites straddling the TEXT_POKE_ARRAY_MAX (256) flush boundary
+	 * without re-overflowing on revert.
+	 */
+	SC_CALL_16(sc_selftest_overflow, sum);
+	SC_CALL_16(sc_selftest_overflow, sum);
+	SC_CALL_4(sc_selftest_overflow, sum);
+	SC_CALL_4(sc_selftest_overflow, sum);
+	return sum;
+}
+
+static int __init test_static_call_batch_late(void)
+{
+	/*
+	 * Run at late_initcall when secondary CPUs are online so batching
+	 * exercises live smp_text_poke_batch_try_add() rather than
+	 * text_poke_early().
+	 */
+	scoped_guard(static_call_batch) {
+		static_call_update(sc_selftest, func_b);
+		static_call_update(sc_selftest, func_a);
+		WARN_ON(static_call_query(sc_selftest) != func_a);
+	}
+	WARN_ON(static_call(sc_selftest)(2) != 3);
+
+	/*
+	 * Pre-fill text_poke_array with 232 sites, then overflow mid-key on a
+	 * 40-site key and revert it in the same batch to catch key eviction.
+	 */
+	WARN_ON(test_sc_fill_sum() != 232 * 3);
+	WARN_ON(test_sc_overflow_sum() != 40 * 3);
+	scoped_guard(static_call_batch) {
+		static_call_update(sc_selftest_fill, func_b);
+		static_call_update(sc_selftest_overflow, func_b);
+		static_call_update(sc_selftest_overflow, func_a);
+	}
+	WARN_ON(test_sc_fill_sum() != 232 * 4);
+	WARN_ON(test_sc_overflow_sum() != 40 * 3);
+
+	return 0;
+}
+late_initcall(test_static_call_batch_late);
+
 #endif /* CONFIG_STATIC_CALL_SELFTEST */

-- 
2.56.1

