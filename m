From: Jim Cromie <jim.cromie@gmail.com>
Date: Sat, 12 Dec 2026 15:47:29 -0700
Subject: [PATCH v6 3/5] jump_label: Add static_key_batch API
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-jump-batch-261128-v6-3-3c6a1664e80e@gmail.com>
References: <20261212-jump-batch-261128-v6-0-3c6a1664e80e@gmail.com>
In-Reply-To: <20261212-jump-batch-261128-v6-0-3c6a1664e80e@gmail.com>
To: Thomas Gleixner <tglx@kernel.org>, Ingo Molnar <mingo@redhat.com>, 
 Borislav Petkov <bp@alien8.de>, Dave Hansen <dave.hansen@linux.intel.com>, 
 x86@kernel.org, "H. Peter Anvin" <hpa@zytor.com>, 
 Peter Zijlstra <peterz@infradead.org>, Josh Poimboeuf <jpoimboe@kernel.org>, 
 Jason Baron <jbaron@akamai.com>, Alice Ryhl <aliceryhl@google.com>, 
 Steven Rostedt <rostedt@goodmis.org>, Ard Biesheuvel <ardb@kernel.org>, 
 Andrew Morton <akpm@linux-foundation.org>, 
 Jim Cromie <jim.cromie@gmail.com>
Cc: linux-kernel@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797115651; l=22556;
 i=jim.cromie@gmail.com; s=20260203; h=from:subject:message-id;
 bh=4iw+nak4sXO7tyhM2vhQUUNon5hbIQcdXEm6oFuprfY=;
 b=cyRbYIYNFhu+mFES8Xl3YpjPBEZPEW8CxbsuzU3qX+vHCuPDEdLl1gvTIv0H9Jt+SPjKH+Mwa
 xTaRiW6m4FdCm1ud4oupYGHY7ZnnQKtpbOP3UPUwlTVcW46PhF5Ws3F
X-Developer-Key: i=jim.cromie@gmail.com; a=ed25519;
 pk=C6E5ODlPQo7ZBynATXH9wg7K6HxP0pIXyf4s38Qw0XE=
X-Endpoint-Received: by B4 Relay for jim.cromie@gmail.com/20260203 with auth_id=958
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Toggling many static keys in a loop -- such as dynamic-debug enabling
thousands of pr_debug() sites -- currently applies text pokes and
cross-CPU sync IPIs once per key.

Existing single-key protocol:

  A key's enabled count is 0 (NOP), >= 1 (JMP, refcounted), or -1
  (enabling in progress). Lockless fast paths handle refcount changes
  while enabled >= 1 (e.g. 1 -> 2, 2 -> 1), because text patching is
  already complete. Any transition involving 0 or -1 bails out of the
  fast path onto jump_label_mutex (under cpus_read_lock()):

  - Enable (0 -> -1 -> [patch] -> 1):
    Under jump_label_mutex, write -1 (which selects JMP), queue and
    apply text pokes, sync CPUs, then release-store 1. While enabled is
    -1, concurrent callers bail out of the fast path and wait on
    jump_label_mutex until patching finishes.

  - Disable (1 -> 0 -> [patch]):
    Under jump_label_mutex, write 0 up front (which selects NOP), queue
    and apply text pokes, and sync CPUs. Writing 0 up front forces
    concurrent inc/enable callers onto jump_label_mutex while patching
    runs.

Batching with static_key_batch_begin/end{,_cpuslocked}():

  Add static_key_batch_begin/end{,_cpuslocked}() and their
  DEFINE_LOCK_GUARD_0(static_key_batch{,_cpuslocked}) guards to hold
  cpus_read_lock() and jump_label_mutex across a batch and record
  batch_owner = current.

  Existing static_key_{enable,disable,slow_inc,slow_dec}{,_cpuslocked}()
  keep their lockless fast paths. On the slow path, batch-aware lock
  guards see batch_owner == current, skip re-locking, queue their pokes,
  and defer __jump_label_finish() until static_key_batch_end() exits --
  making batching transparent to existing static_key clients.

  Deferring patching across multiple keys requires four adjustments:

  1. Deferred -1 -> 1 (and 0-site fast-complete): Record each key with
     queued pokes in jump_label_queue[256] via jump_label_queue_key(),
     deferring arch_jump_label_transform_apply() and -1 -> 1 until
     __jump_label_finish() (at batch end or when the queue fills). Keys
     with no queued pokes, such as 0-site keys, complete -1 -> 1
     immediately without queuing.

  2. In-batch -1 handling: Because enabled keys stay at -1 until
     flush, static_key_disable() must fall through on -1 onto
     jump_label_mutex instead of warning on != 1 and returning early,
     and static_key_dec_not_one() suppresses its -1 warning for
     batch_owner.

  3. Same-batch key revisits: Revisiting an already-queued key (e.g.
     "+p;-p", or inc followed by dec/inc) flushes first via
     jump_label_flush_key(), because x86 validates live text and -1 keys
     are not 1 yet.

  4. Shared _cpuslocked() helpers and module load: Out-of-line
     static_key_*_cpuslocked() entrypoints assert cpus_held and share
     __static_key_*() helpers with the normal entrypoints, preserving
     EXPORT_SYMBOL_GPL() and fast paths while coalescing inside
     guard(static_key_batch_cpuslocked)(). Batches do not nest. Wrap
     jump_label_module_notify() in static_key_batch so module-load
     pokes coalesce, while jump_label_pokes_queued skips text_mutex and
     sync IPIs on MODULE_STATE_GOING, 0-site keys, or empty batches.
     Extend jump_label_test() to cover batching, reversals,
     _cpuslocked(), and inc/dec.

Suggested-by: Peter Zijlstra <peterz@infradead.org>
Signed-off-by: Jim Cromie <jim.cromie@gmail.com>
---
 include/linux/jump_label.h |  40 +++++-
 kernel/jump_label.c        | 339 +++++++++++++++++++++++++++++++++++----------
 2 files changed, 298 insertions(+), 81 deletions(-)

diff --git a/include/linux/jump_label.h b/include/linux/jump_label.h
index c95350a10987..c58ca59d2b63 100644
--- a/include/linux/jump_label.h
+++ b/include/linux/jump_label.h
@@ -231,6 +231,12 @@ extern void static_key_enable_cpuslocked(struct static_key *key);
 extern void static_key_disable_cpuslocked(struct static_key *key);
 extern enum jump_label_type jump_label_init_type(struct jump_entry *entry);
 
+extern void static_key_batch_begin(void);
+extern void static_key_batch_end(void);
+
+extern void static_key_batch_begin_cpuslocked(void);
+extern void static_key_batch_end_cpuslocked(void);
+
 #define STATIC_KEY_INIT_TRUE					\
 	{ .enabled = ATOMIC_INIT(1),				\
 	  .type = JUMP_TYPE_TRUE }
@@ -293,9 +299,6 @@ static inline void static_key_slow_dec(struct static_key *key)
 	atomic_dec(&key->enabled);
 }
 
-#define static_key_slow_inc_cpuslocked(key) static_key_slow_inc(key)
-#define static_key_slow_dec_cpuslocked(key) static_key_slow_dec(key)
-
 static inline int jump_label_text_reserved(void *start, void *end)
 {
 	return 0;
@@ -326,8 +329,31 @@ static inline void static_key_disable(struct static_key *key)
 	atomic_set(&key->enabled, 0);
 }
 
-#define static_key_enable_cpuslocked(k)		static_key_enable((k))
-#define static_key_disable_cpuslocked(k)	static_key_disable((k))
+static inline void static_key_batch_begin(void) { }
+static inline void static_key_batch_end(void) { }
+
+static inline void static_key_batch_begin_cpuslocked(void) { }
+static inline void static_key_batch_end_cpuslocked(void) { }
+
+static inline bool static_key_slow_inc_cpuslocked(struct static_key *key)
+{
+	return static_key_slow_inc(key);
+}
+
+static inline void static_key_slow_dec_cpuslocked(struct static_key *key)
+{
+	static_key_slow_dec(key);
+}
+
+static inline void static_key_enable_cpuslocked(struct static_key *key)
+{
+	static_key_enable(key);
+}
+
+static inline void static_key_disable_cpuslocked(struct static_key *key)
+{
+	static_key_disable(key);
+}
 
 #define STATIC_KEY_INIT_TRUE	{ .enabled = ATOMIC_INIT(1) }
 #define STATIC_KEY_INIT_FALSE	{ .enabled = ATOMIC_INIT(0) }
@@ -335,6 +361,10 @@ static inline void static_key_disable(struct static_key *key)
 #endif	/* CONFIG_JUMP_LABEL */
 
 DEFINE_LOCK_GUARD_0(jump_label_lock, jump_label_lock(), jump_label_unlock())
+DEFINE_LOCK_GUARD_0(static_key_batch, static_key_batch_begin(), static_key_batch_end())
+DEFINE_LOCK_GUARD_0(static_key_batch_cpuslocked,
+		    static_key_batch_begin_cpuslocked(),
+		    static_key_batch_end_cpuslocked())
 
 #define STATIC_KEY_INIT STATIC_KEY_INIT_FALSE
 #define jump_label_enabled static_key_enabled
diff --git a/kernel/jump_label.c b/kernel/jump_label.c
index ab6b774bcfd7..68f2002b810e 100644
--- a/kernel/jump_label.c
+++ b/kernel/jump_label.c
@@ -113,6 +113,95 @@ int static_key_count(struct static_key *key)
 }
 EXPORT_SYMBOL_GPL(static_key_count);
 
+static void __jump_label_finish(void);
+static void jump_label_flush_key(struct static_key *key);
+static void jump_label_queue_key(struct static_key *key, bool pokes_queued);
+
+static struct task_struct *batch_owner;
+
+/*
+ * static_key_batch_begin{,_cpuslocked}() hold jump_label_mutex (and
+ * cpus_read_lock() for the non-_cpuslocked variant) until the matching
+ * _end(), and record the owning task so static_key_{enable,disable,
+ * slow_inc,slow_dec}{,_cpuslocked}() calls from that task queue their
+ * text pokes instead of applying them. Pokes are applied, and newly
+ * enabled keys publish 1, when _end() runs __jump_label_finish().
+ */
+void static_key_batch_begin_cpuslocked(void)
+{
+	lockdep_assert_cpus_held();
+	jump_label_lock();
+	WRITE_ONCE(batch_owner, current);
+}
+
+void static_key_batch_begin(void)
+{
+	cpus_read_lock();
+	static_key_batch_begin_cpuslocked();
+}
+
+void static_key_batch_end_cpuslocked(void)
+{
+	lockdep_assert_cpus_held();
+	lockdep_assert_held(&jump_label_mutex);
+	WARN_ON_ONCE(READ_ONCE(batch_owner) != current);
+
+	__jump_label_finish();
+	WRITE_ONCE(batch_owner, NULL);
+	jump_label_unlock();
+}
+
+void static_key_batch_end(void)
+{
+	static_key_batch_end_cpuslocked();
+	cpus_read_unlock();
+}
+
+static void jump_label_batch_lock(void)
+{
+	if (READ_ONCE(batch_owner) == current) {
+		lockdep_assert_held(&jump_label_mutex);
+		return;
+	}
+
+	jump_label_lock();
+}
+
+static void jump_label_batch_unlock(void)
+{
+	if (READ_ONCE(batch_owner) == current) {
+		lockdep_assert_held(&jump_label_mutex);
+		return;
+	}
+
+	__jump_label_finish();
+	jump_label_unlock();
+}
+
+DEFINE_LOCK_GUARD_0(jump_label_batch_lock, jump_label_batch_lock(), jump_label_batch_unlock())
+
+static void cpus_read_batch_lock(void)
+{
+	if (READ_ONCE(batch_owner) == current) {
+		lockdep_assert_cpus_held();
+		return;
+	}
+
+	cpus_read_lock();
+}
+
+static void cpus_read_batch_unlock(void)
+{
+	if (READ_ONCE(batch_owner) == current) {
+		lockdep_assert_cpus_held();
+		return;
+	}
+
+	cpus_read_unlock();
+}
+
+DEFINE_LOCK_GUARD_0(cpus_read_batch_lock, cpus_read_batch_lock(), cpus_read_batch_unlock())
+
 /*
  * static_key_fast_inc_not_disabled - adds a user for a static key
  * @key: static key that must be already enabled
@@ -136,7 +225,7 @@ bool static_key_fast_inc_not_disabled(struct static_key *key)
 	 *
 	 * The INT_MAX overflow condition is either used by the networking
 	 * code to reset or detected in the slow path of
-	 * static_key_slow_inc_cpuslocked().
+	 * static_key_slow_inc().
 	 */
 	v = atomic_read(&key->enabled);
 	do {
@@ -148,10 +237,8 @@ bool static_key_fast_inc_not_disabled(struct static_key *key)
 }
 EXPORT_SYMBOL_GPL(static_key_fast_inc_not_disabled);
 
-bool static_key_slow_inc_cpuslocked(struct static_key *key)
+static bool __static_key_slow_inc(struct static_key *key)
 {
-	lockdep_assert_cpus_held();
-
 	/*
 	 * Careful if we get concurrent static_key_slow_inc/dec() calls;
 	 * later calls must wait for the first one to _finish_ the
@@ -162,16 +249,11 @@ bool static_key_slow_inc_cpuslocked(struct static_key *key)
 	if (static_key_fast_inc_not_disabled(key))
 		return true;
 
-	guard(mutex)(&jump_label_mutex);
+	guard(jump_label_batch_lock)();
+	jump_label_flush_key(key);
 	/* Try to mark it as 'enabling in progress. */
 	if (!atomic_cmpxchg(&key->enabled, 0, -1)) {
 		jump_label_update(key);
-		/*
-		 * Ensure that when static_key_fast_inc_not_disabled() or
-		 * static_key_dec_not_one() observe the positive value,
-		 * they must also observe all the text changes.
-		 */
-		atomic_set_release(&key->enabled, 1);
 	} else {
 		/*
 		 * While holding the mutex this should never observe
@@ -183,70 +265,80 @@ bool static_key_slow_inc_cpuslocked(struct static_key *key)
 	return true;
 }
 
-bool static_key_slow_inc(struct static_key *key)
+bool static_key_slow_inc_cpuslocked(struct static_key *key)
 {
-	bool ret;
+	lockdep_assert_cpus_held();
+	return __static_key_slow_inc(key);
+}
 
-	cpus_read_lock();
-	ret = static_key_slow_inc_cpuslocked(key);
-	cpus_read_unlock();
-	return ret;
+bool static_key_slow_inc(struct static_key *key)
+{
+	guard(cpus_read_batch_lock)();
+	return __static_key_slow_inc(key);
 }
 EXPORT_SYMBOL_GPL(static_key_slow_inc);
 
-void static_key_enable_cpuslocked(struct static_key *key)
+static void __static_key_enable(struct static_key *key)
 {
+	int val;
+
 	STATIC_KEY_CHECK_USE(key);
-	lockdep_assert_cpus_held();
 
-	if (atomic_read(&key->enabled) > 0) {
-		WARN_ON_ONCE(atomic_read(&key->enabled) != 1);
+	val = atomic_read(&key->enabled);
+	if (val > 0) {
+		WARN_ON_ONCE(val != 1);
 		return;
 	}
 
-	jump_label_lock();
+	guard(jump_label_batch_lock)();
 	if (atomic_read(&key->enabled) == 0) {
+		jump_label_flush_key(key);
 		atomic_set(&key->enabled, -1);
 		jump_label_update(key);
-		/*
-		 * See static_key_slow_inc().
-		 */
-		atomic_set_release(&key->enabled, 1);
 	}
-	jump_label_unlock();
+}
+
+void static_key_enable_cpuslocked(struct static_key *key)
+{
+	lockdep_assert_cpus_held();
+	__static_key_enable(key);
 }
 EXPORT_SYMBOL_GPL(static_key_enable_cpuslocked);
 
 void static_key_enable(struct static_key *key)
 {
-	cpus_read_lock();
-	static_key_enable_cpuslocked(key);
-	cpus_read_unlock();
+	guard(cpus_read_batch_lock)();
+	__static_key_enable(key);
 }
 EXPORT_SYMBOL_GPL(static_key_enable);
 
-void static_key_disable_cpuslocked(struct static_key *key)
+static void __static_key_disable(struct static_key *key)
 {
+	int val;
+
 	STATIC_KEY_CHECK_USE(key);
-	lockdep_assert_cpus_held();
 
-	if (atomic_read(&key->enabled) != 1) {
-		WARN_ON_ONCE(atomic_read(&key->enabled) != 0);
+	val = atomic_read(&key->enabled);
+	if (val == 0 || WARN_ON_ONCE(val > 1))
 		return;
-	}
 
-	jump_label_lock();
+	guard(jump_label_batch_lock)();
+	jump_label_flush_key(key);
 	if (atomic_cmpxchg(&key->enabled, 1, 0) == 1)
 		jump_label_update(key);
-	jump_label_unlock();
+}
+
+void static_key_disable_cpuslocked(struct static_key *key)
+{
+	lockdep_assert_cpus_held();
+	__static_key_disable(key);
 }
 EXPORT_SYMBOL_GPL(static_key_disable_cpuslocked);
 
 void static_key_disable(struct static_key *key)
 {
-	cpus_read_lock();
-	static_key_disable_cpuslocked(key);
-	cpus_read_unlock();
+	guard(cpus_read_batch_lock)();
+	__static_key_disable(key);
 }
 EXPORT_SYMBOL_GPL(static_key_disable);
 
@@ -260,7 +352,7 @@ static bool static_key_dec_not_one(struct static_key *key)
 	 * is an imbalance, which is handled at the call site.
 	 *
 	 * That includes the special case of '-1' which is set in
-	 * static_key_slow_inc_cpuslocked(), but that's harmless as it is
+	 * static_key_slow_inc(), but that's harmless as it is
 	 * fully serialized in the slow path below. By the time this task
 	 * acquires the jump label lock the value is back to one and the
 	 * retry under the lock must succeed.
@@ -273,7 +365,7 @@ static bool static_key_dec_not_one(struct static_key *key)
 		 * people are trying to disable something that wasn't yet fully
 		 * enabled. This suggests an ordering problem on the user side.
 		 */
-		WARN_ON_ONCE(v < 0);
+		WARN_ON_ONCE(v < 0 && READ_ONCE(batch_owner) != current);
 
 		/*
 		 * Warn about underflow, and lie about success in an attempt to
@@ -289,19 +381,19 @@ static bool static_key_dec_not_one(struct static_key *key)
 	return true;
 }
 
-static void __static_key_slow_dec_cpuslocked(struct static_key *key)
+static void __static_key_slow_dec(struct static_key *key)
 {
-	lockdep_assert_cpus_held();
 	int val;
 
 	if (static_key_dec_not_one(key))
 		return;
 
-	guard(mutex)(&jump_label_mutex);
+	guard(jump_label_batch_lock)();
+	jump_label_flush_key(key);
 	val = atomic_read(&key->enabled);
 	/*
 	 * It should be impossible to observe -1 with jump_label_mutex held,
-	 * see static_key_slow_inc_cpuslocked().
+	 * see static_key_slow_inc().
 	 */
 	if (WARN_ON_ONCE(val == -1))
 		return;
@@ -315,33 +407,29 @@ static void __static_key_slow_dec_cpuslocked(struct static_key *key)
 		jump_label_update(key);
 }
 
-static void __static_key_slow_dec(struct static_key *key)
-{
-	cpus_read_lock();
-	__static_key_slow_dec_cpuslocked(key);
-	cpus_read_unlock();
-}
-
-void jump_label_update_timeout(struct work_struct *work)
+void static_key_slow_dec_cpuslocked(struct static_key *key)
 {
-	struct static_key_deferred *key =
-		container_of(work, struct static_key_deferred, work.work);
-	__static_key_slow_dec(&key->key);
+	STATIC_KEY_CHECK_USE(key);
+	lockdep_assert_cpus_held();
+	__static_key_slow_dec(key);
 }
-EXPORT_SYMBOL_GPL(jump_label_update_timeout);
 
 void static_key_slow_dec(struct static_key *key)
 {
 	STATIC_KEY_CHECK_USE(key);
+
+	guard(cpus_read_batch_lock)();
 	__static_key_slow_dec(key);
 }
 EXPORT_SYMBOL_GPL(static_key_slow_dec);
 
-void static_key_slow_dec_cpuslocked(struct static_key *key)
+void jump_label_update_timeout(struct work_struct *work)
 {
-	STATIC_KEY_CHECK_USE(key);
-	__static_key_slow_dec_cpuslocked(key);
+	struct static_key_deferred *key =
+		container_of(work, struct static_key_deferred, work.work);
+	static_key_slow_dec(&key->key);
 }
+EXPORT_SYMBOL_GPL(jump_label_update_timeout);
 
 void __static_key_slow_dec_deferred(struct static_key *key,
 				    struct delayed_work *work,
@@ -489,22 +577,85 @@ static bool jump_label_can_update(struct jump_entry *entry, bool init)
 }
 
 #ifndef HAVE_JUMP_LABEL_BATCH
-static void __jump_label_update(struct static_key *key,
+static void __jump_label_finish(void) { }
+static void jump_label_flush_key(struct static_key *key) { }
+
+static void jump_label_queue_key(struct static_key *key, bool pokes_queued)
+{
+	if (atomic_read(&key->enabled) == -1)
+		atomic_set_release(&key->enabled, 1);
+}
+
+static bool __jump_label_update(struct static_key *key,
 				struct jump_entry *entry,
 				struct jump_entry *stop,
 				bool init)
 {
+	bool queued = false;
+
 	for (; (entry < stop) && (jump_entry_key(entry) == key); entry++) {
-		if (jump_label_can_update(entry, init))
+		if (jump_label_can_update(entry, init)) {
 			arch_jump_label_transform(entry, jump_label_type(entry));
+			queued = true;
+		}
 	}
+	return queued;
 }
 #else
-static void __jump_label_update(struct static_key *key,
+
+#ifndef JUMP_LABEL_BATCH_SIZE
+#define JUMP_LABEL_BATCH_SIZE 256
+#endif
+
+static struct static_key *jump_label_queue[JUMP_LABEL_BATCH_SIZE];
+static unsigned int jump_label_nr_queued;
+static bool jump_label_pokes_queued;
+
+static void __jump_label_finish(void)
+{
+	if (jump_label_pokes_queued) {
+		arch_jump_label_transform_apply();
+		jump_label_pokes_queued = false;
+	}
+	for (unsigned int i = 0; i < jump_label_nr_queued; i++) {
+		struct static_key *key = jump_label_queue[i];
+
+		if (atomic_read(&key->enabled) == -1)
+			atomic_set_release(&key->enabled, 1);
+	}
+	jump_label_nr_queued = 0;
+}
+
+static void jump_label_flush_key(struct static_key *key)
+{
+	for (unsigned int i = 0; i < jump_label_nr_queued; i++) {
+		if (jump_label_queue[i] == key) {
+			__jump_label_finish();
+			return;
+		}
+	}
+}
+
+static void jump_label_queue_key(struct static_key *key, bool pokes_queued)
+{
+	if (!pokes_queued) {
+		if (atomic_read(&key->enabled) == -1)
+			atomic_set_release(&key->enabled, 1);
+		return;
+	}
+
+	jump_label_queue[jump_label_nr_queued++] = key;
+	if (jump_label_nr_queued >= JUMP_LABEL_BATCH_SIZE)
+		__jump_label_finish();
+}
+
+static bool __jump_label_update(struct static_key *key,
 				struct jump_entry *entry,
 				struct jump_entry *stop,
 				bool init)
 {
+	bool queued = false;
+
 	for (; (entry < stop) && (jump_entry_key(entry) == key); entry++) {
 
 		if (!jump_label_can_update(entry, init))
@@ -514,11 +665,14 @@ static void __jump_label_update(struct static_key *key,
 			/*
 			 * Queue is full: Apply the current queue and try again.
 			 */
-			arch_jump_label_transform_apply();
+			jump_label_pokes_queued = true;
+			__jump_label_finish();
 			BUG_ON(!arch_jump_label_transform_queue(entry, jump_label_type(entry)));
 		}
+		jump_label_pokes_queued = true;
+		queued = true;
 	}
-	arch_jump_label_transform_apply();
+	return queued;
 }
 #endif
 
@@ -662,9 +816,10 @@ static int __jump_label_mod_text_reserved(void *start, void *end)
 	return ret;
 }
 
-static void __jump_label_mod_update(struct static_key *key)
+static bool __jump_label_mod_update(struct static_key *key)
 {
 	struct static_key_mod *mod;
+	bool queued = false;
 
 	for (mod = static_key_mod(key); mod; mod = mod->next) {
 		struct jump_entry *stop;
@@ -682,9 +837,10 @@ static void __jump_label_mod_update(struct static_key *key)
 			stop = __stop___jump_table;
 		else
 			stop = m->jump_entries + m->num_jump_entries;
-		__jump_label_update(key, mod->entries, stop,
-				    m && m->state == MODULE_STATE_COMING);
+		queued |= __jump_label_update(key, mod->entries, stop,
+					      m && m->state == MODULE_STATE_COMING);
 	}
+	return queued;
 }
 
 static int jump_label_add_module(struct module *mod)
@@ -819,8 +975,7 @@ jump_label_module_notify(struct notifier_block *self, unsigned long val,
 	struct module *mod = data;
 	int ret = 0;
 
-	cpus_read_lock();
-	jump_label_lock();
+	guard(static_key_batch)();
 
 	switch (val) {
 	case MODULE_STATE_COMING:
@@ -835,9 +990,6 @@ jump_label_module_notify(struct notifier_block *self, unsigned long val,
 		break;
 	}
 
-	jump_label_unlock();
-	cpus_read_unlock();
-
 	return notifier_from_errno(ret);
 }
 
@@ -887,11 +1039,13 @@ static void jump_label_update(struct static_key *key)
 	struct jump_entry *stop = __stop___jump_table;
 	bool init = system_state < SYSTEM_RUNNING;
 	struct jump_entry *entry;
+	bool queued = false;
 #ifdef CONFIG_MODULES
 	struct module *mod;
 
 	if (static_key_linked(key)) {
-		__jump_label_mod_update(key);
+		queued = __jump_label_mod_update(key);
+		jump_label_queue_key(key, queued);
 		return;
 	}
 
@@ -906,7 +1060,8 @@ static void jump_label_update(struct static_key *key)
 	entry = static_key_entries(key);
 	/* if there are no users, entry can be NULL */
 	if (entry)
-		__jump_label_update(key, entry, stop, init);
+		queued = __jump_label_update(key, entry, stop, init);
+	jump_label_queue_key(key, queued);
 }
 
 #ifdef CONFIG_STATIC_KEYS_SELFTEST
@@ -939,6 +1094,38 @@ static __init int jump_label_test(void)
 
 		static_branch_enable(&sk_true);
 		static_branch_disable(&sk_false);
+
+		scoped_guard(static_key_batch) {
+			static_branch_disable(&sk_true);
+			static_branch_enable(&sk_false);
+		}
+
+		WARN_ON(static_key_enabled(&sk_true.key) == true);
+		WARN_ON(static_key_enabled(&sk_false.key) == false);
+		WARN_ON(static_branch_likely(&sk_true));
+		WARN_ON(static_branch_unlikely(&sk_true));
+		WARN_ON(!static_branch_likely(&sk_false));
+		WARN_ON(!static_branch_unlikely(&sk_false));
+
+		/* Same-batch reversals, _cpuslocked calls, and inc/dec */
+		scoped_guard(static_key_batch) {
+			static_branch_enable_cpuslocked(&sk_true);
+			static_branch_disable(&sk_true);
+			static_branch_enable(&sk_true);
+
+			static_branch_disable(&sk_false);
+			static_branch_inc(&sk_false);
+			static_branch_inc(&sk_false);
+			static_branch_dec(&sk_false);
+			static_branch_dec(&sk_false);
+		}
+
+		WARN_ON(static_key_enabled(&sk_true.key) != true);
+		WARN_ON(static_key_enabled(&sk_false.key) != false);
+		WARN_ON(!static_branch_likely(&sk_true));
+		WARN_ON(!static_branch_unlikely(&sk_true));
+		WARN_ON(static_branch_likely(&sk_false));
+		WARN_ON(static_branch_unlikely(&sk_false));
 	}
 
 	return 0;

-- 
2.56.1

