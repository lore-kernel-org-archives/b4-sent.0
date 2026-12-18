From: Jim Cromie <jim.cromie@gmail.com>
Date: Fri, 18 Dec 2026 11:04:22 -0700
Subject: [PATCH v4 1/7] jump_label: Hold text_mutex across static_key_batch
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-tracepoint-batch-v4-1-332f72c47853@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797617063; l=5595;
 i=jim.cromie@gmail.com; s=20260203; h=from:subject:message-id;
 bh=o+ncVVffqG5ojIWhvgKnVxl4lOl+kEsKZIdOxHF07nQ=;
 b=uERMLk+SEglpdN5/l9mFYe22W9WWZKZ3ARIpc0VUFTQt3jHNixYy5tqMe0si2pJmMQuTLuZLh
 NkO5imdFaoWB9p1aoVm27cPdIb0OjjUaeINMGAyYjjh34740OpHA0zj
X-Developer-Key: i=jim.cromie@gmail.com; a=ed25519;
 pk=C6E5ODlPQo7ZBynATXH9wg7K6HxP0pIXyf4s38Qw0XE=
X-Endpoint-Received: by B4 Relay for jim.cromie@gmail.com/20260203 with auth_id=958
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

arch_jump_label_transform_queue() on x86 and riscv currently acquires
and releases text_mutex per callsite while jump_label_mutex stays held
across static_key_batch. That leaves x86's shared text_poke_array
unprotected between queue() and apply() against concurrent text_poke
batch users (such as static_call_batch).

Acquire text_mutex under jump_label_mutex across static_key_batch and
jump_label_batch_lock() when HAVE_JUMP_LABEL_BATCH is defined, and
assert text_mutex held in x86 arch_jump_label_transform_queue()/apply()
and riscv arch_jump_label_transform_queue() so text_poke_array remains
exclusively owned for the duration of a batch.

Suggested-by: Peter Zijlstra <peterz@infradead.org>
Signed-off-by: Jim Cromie <jim.cromie@gmail.com>
---
 arch/riscv/kernel/jump_label.c |  3 +--
 arch/x86/kernel/jump_label.c   | 19 ++++++++-----------
 kernel/jump_label.c            | 38 +++++++++++++++++++++++++++++++++-----
 3 files changed, 42 insertions(+), 18 deletions(-)

diff --git a/arch/riscv/kernel/jump_label.c b/arch/riscv/kernel/jump_label.c
index b4c1a6a3fbd2..e985d55f9258 100644
--- a/arch/riscv/kernel/jump_label.c
+++ b/arch/riscv/kernel/jump_label.c
@@ -41,9 +41,8 @@ bool arch_jump_label_transform_queue(struct jump_entry *entry,
 		patch_insn_write(addr, &insn, sizeof(insn));
 		riscv_patch_in_stop_machine = 0;
 	} else {
-		mutex_lock(&text_mutex);
+		lockdep_assert_held(&text_mutex);
 		patch_insn_write(addr, &insn, sizeof(insn));
-		mutex_unlock(&text_mutex);
 	}
 
 	return true;
diff --git a/arch/x86/kernel/jump_label.c b/arch/x86/kernel/jump_label.c
index 4a7daea5ce6e..89068499e292 100644
--- a/arch/x86/kernel/jump_label.c
+++ b/arch/x86/kernel/jump_label.c
@@ -120,31 +120,28 @@ void arch_jump_label_transform(struct jump_entry *entry,
 	jump_label_transform(entry, type, 0);
 }
 
-bool arch_jump_label_transform_queue(struct jump_entry *entry,
-				     enum jump_label_type type)
+bool __ref arch_jump_label_transform_queue(struct jump_entry *entry,
+					   enum jump_label_type type)
 {
 	struct jump_label_patch jlp;
-	bool queued;
+
+	lockdep_assert_held(&text_mutex);
 
 	if (system_state == SYSTEM_BOOTING) {
 		/*
 		 * Fallback to the non-batching mode.
 		 */
-		arch_jump_label_transform(entry, type);
+		__jump_label_transform(entry, type, 0);
 		return true;
 	}
 
-	mutex_lock(&text_mutex);
 	jlp = __jump_label_patch(entry, type);
-	queued = smp_text_poke_batch_try_add((void *)jump_entry_code(entry),
-					     jlp.code, jlp.size, NULL);
-	mutex_unlock(&text_mutex);
-	return queued;
+	return smp_text_poke_batch_try_add((void *)jump_entry_code(entry),
+					    jlp.code, jlp.size, NULL);
 }
 
 void arch_jump_label_transform_apply(void)
 {
-	mutex_lock(&text_mutex);
+	lockdep_assert_held(&text_mutex);
 	smp_text_poke_batch_finish();
-	mutex_unlock(&text_mutex);
 }
diff --git a/kernel/jump_label.c b/kernel/jump_label.c
index 68f2002b810e..6cc63fa71c49 100644
--- a/kernel/jump_label.c
+++ b/kernel/jump_label.c
@@ -119,18 +119,40 @@ static void jump_label_queue_key(struct static_key *key, bool pokes_queued);
 
 static struct task_struct *batch_owner;
 
+#ifdef HAVE_JUMP_LABEL_BATCH
+static inline void jump_label_text_lock(void)
+{
+	mutex_lock(&text_mutex);
+}
+
+static inline void jump_label_text_unlock(void)
+{
+	mutex_unlock(&text_mutex);
+}
+
+static inline void jump_label_text_assert_held(void)
+{
+	lockdep_assert_held(&text_mutex);
+}
+#else
+static inline void jump_label_text_lock(void) { }
+static inline void jump_label_text_unlock(void) { }
+static inline void jump_label_text_assert_held(void) { }
+#endif
+
 /*
- * static_key_batch_begin{,_cpuslocked}() hold jump_label_mutex (and
- * cpus_read_lock() for the non-_cpuslocked variant) until the matching
- * _end(), and record the owning task so static_key_{enable,disable,
- * slow_inc,slow_dec}{,_cpuslocked}() calls from that task queue their
- * text pokes instead of applying them. Pokes are applied, and newly
+ * static_key_batch_begin{,_cpuslocked}() hold jump_label_mutex and
+ * text_mutex (and cpus_read_lock() for the non-_cpuslocked variant) until
+ * the matching _end(), and record the owning task so static_key_{enable,
+ * disable,slow_inc,slow_dec}{,_cpuslocked}() calls from that task queue
+ * their text pokes instead of applying them. Pokes are applied, and newly
  * enabled keys publish 1, when _end() runs __jump_label_finish().
  */
 void static_key_batch_begin_cpuslocked(void)
 {
 	lockdep_assert_cpus_held();
 	jump_label_lock();
+	jump_label_text_lock();
 	WRITE_ONCE(batch_owner, current);
 }
 
@@ -144,10 +166,12 @@ void static_key_batch_end_cpuslocked(void)
 {
 	lockdep_assert_cpus_held();
 	lockdep_assert_held(&jump_label_mutex);
+	jump_label_text_assert_held();
 	WARN_ON_ONCE(READ_ONCE(batch_owner) != current);
 
 	__jump_label_finish();
 	WRITE_ONCE(batch_owner, NULL);
+	jump_label_text_unlock();
 	jump_label_unlock();
 }
 
@@ -161,20 +185,24 @@ static void jump_label_batch_lock(void)
 {
 	if (READ_ONCE(batch_owner) == current) {
 		lockdep_assert_held(&jump_label_mutex);
+		jump_label_text_assert_held();
 		return;
 	}
 
 	jump_label_lock();
+	jump_label_text_lock();
 }
 
 static void jump_label_batch_unlock(void)
 {
 	if (READ_ONCE(batch_owner) == current) {
 		lockdep_assert_held(&jump_label_mutex);
+		jump_label_text_assert_held();
 		return;
 	}
 
 	__jump_label_finish();
+	jump_label_text_unlock();
 	jump_label_unlock();
 }
 

-- 
2.56.1

