From: Jim Cromie <jim.cromie@gmail.com>
Date: Fri, 18 Dec 2026 11:04:23 -0700
Subject: [PATCH v4 2/7] x86/static_call: Add
 arch_static_call_transform_queue() and apply()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-tracepoint-batch-v4-2-332f72c47853@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797617063; l=8410;
 i=jim.cromie@gmail.com; s=20260203; h=from:subject:message-id;
 bh=JjGiTpCULJL5lT/zgyvEA1OUfS7zvg0W0T18ghQmv48=;
 b=5gsSoXGg17oSHpg/C/2vqMS5o+JDLF7KXhMqx5R0aczz8f8UoRLG+8qHJphD9uI9LfyilqubD
 5WMoEbbyWdvChZVGZB2ioyf3Si2CTJlty2fT+YvqsQPGlpcbK3MqxMR
X-Developer-Key: i=jim.cromie@gmail.com; a=ed25519;
 pk=C6E5ODlPQo7ZBynATXH9wg7K6HxP0pIXyf4s38Qw0XE=
X-Endpoint-Received: by B4 Relay for jim.cromie@gmail.com/20260203 with auth_id=958
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

arch_static_call_transform() on x86 patches each trampoline and inline
callsite through smp_text_poke_single(), sending a full set of
cross-CPU text-poke IPIs for every individual site even within a
single static_call_update().

Expose queued static_call patching hooks mirroring jump_label on the
shared text_poke_array:

1. Define HAVE_STATIC_CALL_BATCH in arch/x86/include/asm/static_call.h
   (when CONFIG_HAVE_STATIC_CALL_INLINE is enabled) and declare
   arch_static_call_transform_queue() and
   arch_static_call_transform_apply() in include/linux/static_call.h.

2. Add smp_text_poke_batch_queued() in arch/x86/kernel/alternative.c
   to report whether an address is already staged in text_poke_array.

3. Add a batch flag to __static_call_transform() that elides live-text
   memcmp() no-ops unless already queued in text_poke_array, and queues
   pokes into text_poke_array via smp_text_poke_batch_try_add().

4. Implement arch_static_call_transform_queue() (using synchronous
   transforms when SYSTEM_BOOTING) and
   arch_static_call_transform_apply() via smp_text_poke_batch_finish(),
   both asserting text_mutex held so text_poke_array remains serialized
   across the batch.

Signed-off-by: Jim Cromie <jim.cromie@gmail.com>
---
 arch/x86/include/asm/static_call.h   |  4 ++
 arch/x86/include/asm/text-patching.h |  1 +
 arch/x86/kernel/alternative.c        | 16 ++++++++
 arch/x86/kernel/static_call.c        | 74 +++++++++++++++++++++++++++++++-----
 include/linux/static_call.h          |  4 ++
 5 files changed, 90 insertions(+), 9 deletions(-)

diff --git a/arch/x86/include/asm/static_call.h b/arch/x86/include/asm/static_call.h
index 4cd725a8fe91..6e363020395d 100644
--- a/arch/x86/include/asm/static_call.h
+++ b/arch/x86/include/asm/static_call.h
@@ -4,6 +4,10 @@
 
 #include <asm/text-patching.h>
 
+#ifdef CONFIG_HAVE_STATIC_CALL_INLINE
+#define HAVE_STATIC_CALL_BATCH
+#endif
+
 /*
  * For CONFIG_HAVE_STATIC_CALL_INLINE, this is a temporary trampoline which
  * uses the current value of the key->func pointer to do an indirect jump to
diff --git a/arch/x86/include/asm/text-patching.h b/arch/x86/include/asm/text-patching.h
index de43b5266867..bc88c22b64a6 100644
--- a/arch/x86/include/asm/text-patching.h
+++ b/arch/x86/include/asm/text-patching.h
@@ -41,6 +41,7 @@ extern void *text_poke_set(void *addr, int c, size_t len);
 extern int smp_text_poke_int3_handler(struct pt_regs *regs);
 extern void smp_text_poke_single(void *addr, const void *opcode, size_t len, const void *emulate);
 
+bool smp_text_poke_batch_queued(void *addr);
 bool smp_text_poke_batch_try_add(void *addr, const void *opcode, size_t len, const void *emulate);
 extern void smp_text_poke_batch_add(void *addr, const void *opcode, size_t len, const void *emulate);
 extern void smp_text_poke_batch_finish(void);
diff --git a/arch/x86/kernel/alternative.c b/arch/x86/kernel/alternative.c
index 37bda9cadb69..a6deffd63480 100644
--- a/arch/x86/kernel/alternative.c
+++ b/arch/x86/kernel/alternative.c
@@ -3075,6 +3075,22 @@ static bool text_poke_find_slot(void *addr, int *pos)
 	return true;
 }
 
+/**
+ * smp_text_poke_batch_queued() -- check whether @addr is staged in batch
+ * @addr:	address to check
+ *
+ * The caller must hold @text_mutex.
+ *
+ * Return: true if @addr is already queued in @text_poke_array.
+ */
+bool smp_text_poke_batch_queued(void *addr)
+{
+	int pos;
+
+	lockdep_assert_held(&text_mutex);
+	return !text_poke_find_slot(addr, &pos);
+}
+
 /**
  * smp_text_poke_batch_try_add() -- queue a batched live-kernel text poke
  * @addr:	address to patch
diff --git a/arch/x86/kernel/static_call.c b/arch/x86/kernel/static_call.c
index bab9406e6d6a..f47882329fe1 100644
--- a/arch/x86/kernel/static_call.c
+++ b/arch/x86/kernel/static_call.c
@@ -72,8 +72,8 @@ asm (".global __static_call_return\n\t"
      "ret; int3\n\t"
      ".size __static_call_return, . - __static_call_return \n\t");
 
-static void __ref __static_call_transform(void *insn, enum insn_type type,
-					  void *func, bool modinit)
+static bool __ref __static_call_transform(void *insn, enum insn_type type,
+					  void *func, bool modinit, bool batch)
 {
 	const void *emulate = NULL;
 	int size = CALL_INSN_SIZE;
@@ -133,13 +133,20 @@ static void __ref __static_call_transform(void *insn, enum insn_type type,
 		break;
 	}
 
-	if (memcmp(insn, code, size) == 0)
-		return;
+	if ((!batch || !smp_text_poke_batch_queued(insn)) &&
+	    memcmp(insn, code, size) == 0)
+		return true;
 
-	if (system_state == SYSTEM_BOOTING || modinit)
-		return text_poke_early(insn, code, size);
+	if (system_state == SYSTEM_BOOTING || modinit) {
+		text_poke_early(insn, code, size);
+		return true;
+	}
+
+	if (batch)
+		return smp_text_poke_batch_try_add(insn, code, size, emulate);
 
 	smp_text_poke_single(insn, code, size, emulate);
+	return true;
 }
 
 static void __static_call_validate(u8 *insn, bool tail, bool tramp)
@@ -196,18 +203,67 @@ void arch_static_call_transform(void *site, void *tramp, void *func, bool tail)
 
 	if (tramp && !site) {
 		__static_call_validate(tramp, true, true);
-		__static_call_transform(tramp, __sc_insn(!func, true), func, false);
+		__static_call_transform(tramp, __sc_insn(!func, true), func, false, false);
 	}
 
 	if (IS_ENABLED(CONFIG_HAVE_STATIC_CALL_INLINE) && site) {
 		__static_call_validate(site, tail, false);
-		__static_call_transform(site, __sc_insn(!func, tail), func, false);
+		__static_call_transform(site, __sc_insn(!func, tail), func, false, false);
 	}
 
 	mutex_unlock(&text_mutex);
 }
 EXPORT_SYMBOL_GPL(arch_static_call_transform);
 
+#ifdef HAVE_STATIC_CALL_BATCH
+/**
+ * arch_static_call_transform_queue() - queue a static_call text patch
+ * @site:	inline callsite address (or NULL for trampoline-only)
+ * @tramp:	trampoline address (or NULL)
+ * @func:	target function (or NULL for NOP/RET)
+ * @tail:	true for tail-call sites
+ *
+ * Stages the patch into @text_poke_array without flushing. Callers must hold
+ * @text_mutex across queue and apply calls.
+ *
+ * Return: true if queued (or handled synchronously during SYSTEM_BOOTING),
+ * false if @text_poke_array is full or an address is already queued.
+ */
+bool arch_static_call_transform_queue(void *site, void *tramp, void *func, bool tail)
+{
+	bool batch = system_state != SYSTEM_BOOTING;
+	bool queued = true;
+
+	lockdep_assert_held(&text_mutex);
+
+	if (tramp && !site) {
+		__static_call_validate(tramp, true, true);
+		queued = __static_call_transform(tramp, __sc_insn(!func, true),
+						 func, false, batch);
+	}
+
+	if (queued && IS_ENABLED(CONFIG_HAVE_STATIC_CALL_INLINE) && site) {
+		__static_call_validate(site, tail, false);
+		queued = __static_call_transform(site, __sc_insn(!func, tail),
+						 func, false, batch);
+	}
+
+	return queued;
+}
+
+/**
+ * arch_static_call_transform_apply() - apply queued static_call patches
+ *
+ * Flushes @text_poke_array via smp_text_poke_batch_finish(). Callers must
+ * hold @text_mutex.
+ */
+void arch_static_call_transform_apply(void)
+{
+	lockdep_assert_held(&text_mutex);
+	smp_text_poke_batch_finish();
+}
+#endif /* HAVE_STATIC_CALL_BATCH */
+
 noinstr void __static_call_update_early(void *tramp, void *func)
 {
 	BUG_ON(system_state != SYSTEM_BOOTING);
@@ -250,7 +306,7 @@ bool __static_call_fixup(void *tramp, u8 op, void *dest)
 
 	mutex_lock(&text_mutex);
 	if (op == RET_INSN_OPCODE || dest == &__x86_return_thunk)
-		__static_call_transform(tramp, RET, NULL, true);
+		__static_call_transform(tramp, RET, NULL, true, false);
 	mutex_unlock(&text_mutex);
 
 	return true;
diff --git a/include/linux/static_call.h b/include/linux/static_call.h
index 78a77a4ae0ea..2f8a83825e62 100644
--- a/include/linux/static_call.h
+++ b/include/linux/static_call.h
@@ -179,6 +179,10 @@ struct static_call_tramp_key {
 };
 
 extern void __static_call_update(struct static_call_key *key, void *tramp, void *func);
+#ifdef HAVE_STATIC_CALL_BATCH
+bool arch_static_call_transform_queue(void *site, void *tramp, void *func, bool tail);
+void arch_static_call_transform_apply(void);
+#endif
 extern int static_call_mod_init(struct module *mod);
 extern int static_call_text_reserved(void *start, void *end);
 

-- 
2.56.1

