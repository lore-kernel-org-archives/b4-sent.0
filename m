From: Jim Cromie <jim.cromie@gmail.com>
Date: Tue, 15 Dec 2026 11:34:00 -0700
Subject: [PATCH RFC v2 1/6] x86/static_call: Add
 arch_static_call_transform_queue() and apply()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-tracepoint-batch-v2-1-16398b5669ca@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797359651; l=12420;
 i=jim.cromie@gmail.com; s=20260203; h=from:subject:message-id;
 bh=hSWDu9/W9u6+NQU8vBDy8jXz33xGaSPl6Ci28CTg8Vs=;
 b=/yNwRIH7tVq4LNjnxwy3n8uBqw1ihknSYxlnRFhXgG+eHH2ANred5CXqUnpJJdYpD+M9VNW18
 cYu7h7Z/r3DCMsaIQ31lncYQjTqUWbx1N0a8B2GiNvrZNWFOlncBlTa
X-Developer-Key: i=jim.cromie@gmail.com; a=ed25519;
 pk=C6E5ODlPQo7ZBynATXH9wg7K6HxP0pIXyf4s38Qw0XE=
X-Endpoint-Received: by B4 Relay for jim.cromie@gmail.com/20260203 with auth_id=958
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

arch_static_call_transform() on x86 patches each trampoline and inline
callsite through smp_text_poke_single(), sending a full set of
cross-CPU text-poke IPIs for every individual site even within a
single static_call_update().

Expose queued static_call patching hooks mirroring jump_label, while
isolating static_call from jump_label's global text_poke_array:

1. Define HAVE_STATIC_CALL_BATCH in arch/x86/include/asm/static_call.h
   and declare arch_static_call_transform_queue() and
   arch_static_call_transform_apply() in include/linux/static_call.h.

2. Factor smp_text_poke_array_try_add() and smp_text_poke_array_finish()
   out of text_poke_array in arch/x86/kernel/alternative.c so callers
   can stage entries in a private struct smp_text_poke_array without
   holding text_mutex between queue and apply, then flush atomically
   under text_mutex.

3. Add a batch flag to __static_call_transform() that skips live-text
   memcmp() short-circuiting and queues pokes into sc_poke_array via
   smp_text_poke_array_try_add().

4. Implement arch_static_call_transform_queue() (falling back to
   arch_static_call_transform() while SYSTEM_BOOTING) and
   arch_static_call_transform_apply() via smp_text_poke_array_finish()
   under text_mutex.

Signed-off-by: Jim Cromie <jim.cromie@gmail.com>
---
 arch/x86/include/asm/static_call.h   |  2 +
 arch/x86/include/asm/text-patching.h | 21 +++++++++
 arch/x86/kernel/alternative.c        | 87 +++++++++++++++++++++---------------
 arch/x86/kernel/static_call.c        | 58 ++++++++++++++++++++----
 include/linux/static_call.h          |  5 +++
 5 files changed, 128 insertions(+), 45 deletions(-)

diff --git a/arch/x86/include/asm/static_call.h b/arch/x86/include/asm/static_call.h
index 4cd725a8fe91..905ae5eeca04 100644
--- a/arch/x86/include/asm/static_call.h
+++ b/arch/x86/include/asm/static_call.h
@@ -4,6 +4,8 @@
 
 #include <asm/text-patching.h>
 
+#define HAVE_STATIC_CALL_BATCH
+
 /*
  * For CONFIG_HAVE_STATIC_CALL_INLINE, this is a temporary trampoline which
  * uses the current value of the key->func pointer to do an indirect jump to
diff --git a/arch/x86/include/asm/text-patching.h b/arch/x86/include/asm/text-patching.h
index de43b5266867..23dcc16d6051 100644
--- a/arch/x86/include/asm/text-patching.h
+++ b/arch/x86/include/asm/text-patching.h
@@ -13,6 +13,24 @@
  */
 #define TEXT_POKE_MAX_OPCODE_SIZE	5
 
+struct smp_text_poke_loc {
+	/* addr := _stext + rel_addr */
+	s32 rel_addr;
+	s32 disp;
+	u8 len;
+	u8 opcode;
+	const u8 text[TEXT_POKE_MAX_OPCODE_SIZE];
+	/* see smp_text_poke_batch_finish() */
+	u8 old;
+};
+
+#define TEXT_POKE_ARRAY_MAX (PAGE_SIZE / sizeof(struct smp_text_poke_loc))
+
+struct smp_text_poke_array {
+	struct smp_text_poke_loc vec[TEXT_POKE_ARRAY_MAX];
+	int nr_entries;
+};
+
 extern void text_poke_early(void *addr, const void *opcode, size_t len);
 
 extern void text_poke_apply_relocation(u8 *buf, const u8 * const instr, size_t instrlen, u8 *repl, size_t repl_len);
@@ -42,6 +60,9 @@ extern int smp_text_poke_int3_handler(struct pt_regs *regs);
 extern void smp_text_poke_single(void *addr, const void *opcode, size_t len, const void *emulate);
 
 bool smp_text_poke_batch_try_add(void *addr, const void *opcode, size_t len, const void *emulate);
+bool smp_text_poke_array_try_add(struct smp_text_poke_array *arr, void *addr,
+				 const void *opcode, size_t len, const void *emulate);
+void smp_text_poke_array_finish(struct smp_text_poke_array *arr);
 extern void smp_text_poke_batch_add(void *addr, const void *opcode, size_t len, const void *emulate);
 extern void smp_text_poke_batch_finish(void);
 
diff --git a/arch/x86/kernel/alternative.c b/arch/x86/kernel/alternative.c
index 37bda9cadb69..62e7c5f0ab69 100644
--- a/arch/x86/kernel/alternative.c
+++ b/arch/x86/kernel/alternative.c
@@ -2647,23 +2647,7 @@ void smp_text_poke_sync_each_cpu(void)
  * this thing. When len == 6 everything is prefixed with 0x0f and we map
  * opcode to Jcc.d8, using len to distinguish.
  */
-struct smp_text_poke_loc {
-	/* addr := _stext + rel_addr */
-	s32 rel_addr;
-	s32 disp;
-	u8 len;
-	u8 opcode;
-	const u8 text[TEXT_POKE_MAX_OPCODE_SIZE];
-	/* see smp_text_poke_batch_finish() */
-	u8 old;
-};
-
-#define TEXT_POKE_ARRAY_MAX (PAGE_SIZE / sizeof(struct smp_text_poke_loc))
-
-static struct smp_text_poke_array {
-	struct smp_text_poke_loc vec[TEXT_POKE_ARRAY_MAX];
-	int nr_entries;
-} text_poke_array;
+static struct smp_text_poke_array text_poke_array;
 
 static DEFINE_PER_CPU(atomic_t, text_poke_array_refs);
 
@@ -2955,17 +2939,19 @@ void smp_text_poke_batch_finish(void)
 	text_poke_array.nr_entries = 0;
 }
 
-static void __smp_text_poke_batch_add(void *addr, const void *opcode, size_t len, const void *emulate, int pos)
+static void __smp_text_poke_batch_add(struct smp_text_poke_array *arr,
+				      void *addr, const void *opcode,
+				      size_t len, const void *emulate, int pos)
 {
 	struct smp_text_poke_loc *tpl;
 	struct insn insn;
 	int ret, i = 0;
 
-	tpl = &text_poke_array.vec[pos];
-	if (pos < text_poke_array.nr_entries)
+	tpl = &arr->vec[pos];
+	if (pos < arr->nr_entries)
 		memmove(tpl + 1, tpl,
-			(text_poke_array.nr_entries - pos) * sizeof(*tpl));
-	text_poke_array.nr_entries++;
+			(arr->nr_entries - pos) * sizeof(*tpl));
+	arr->nr_entries++;
 
 	if (len == 6)
 		i = 1;
@@ -3048,33 +3034,67 @@ static void __smp_text_poke_batch_add(void *addr, const void *opcode, size_t len
  * Return: true with *@pos set if @addr is not yet queued, or false if @addr
  * is already in vec[] (caller must finish() the current batch first).
  */
-static bool text_poke_find_slot(void *addr, int *pos)
+static bool text_poke_find_slot(struct smp_text_poke_array *arr,
+				void *addr, int *pos)
 {
-	int nr = text_poke_array.nr_entries;
+	int nr = arr->nr_entries;
 	int lo = 0, hi = nr;
 
 	WARN_ON_ONCE(!addr);
 
 	*pos = nr;
-	if (!nr || addr > text_poke_addr(&text_poke_array.vec[nr - 1]))
+	if (!nr || addr > text_poke_addr(&arr->vec[nr - 1]))
 		return true;
 
 	while (lo < hi) {
 		int mid = (lo + hi) >> 1;
 
-		if (addr > text_poke_addr(&text_poke_array.vec[mid]))
+		if (addr > text_poke_addr(&arr->vec[mid]))
 			lo = mid + 1;
 		else
 			hi = mid;
 	}
 
-	if (addr == text_poke_addr(&text_poke_array.vec[lo]))
+	if (addr == text_poke_addr(&arr->vec[lo]))
 		return false;
 
 	*pos = lo;
 	return true;
 }
 
+bool __ref smp_text_poke_array_try_add(struct smp_text_poke_array *arr,
+				       void *addr, const void *opcode,
+				       size_t len, const void *emulate)
+{
+	int pos;
+
+	if (arr->nr_entries == TEXT_POKE_ARRAY_MAX ||
+	    !text_poke_find_slot(arr, addr, &pos))
+		return false;
+
+	__smp_text_poke_batch_add(arr, addr, opcode, len, emulate, pos);
+	return true;
+}
+
+void smp_text_poke_array_finish(struct smp_text_poke_array *arr)
+{
+	lockdep_assert_held(&text_mutex);
+
+	if (!arr->nr_entries)
+		return;
+
+	/* Flush any pending global queue entries before reusing text_poke_array. */
+	if (text_poke_array.nr_entries)
+		smp_text_poke_batch_finish();
+
+	memcpy(text_poke_array.vec, arr->vec,
+	       arr->nr_entries * sizeof(arr->vec[0]));
+	text_poke_array.nr_entries = arr->nr_entries;
+	arr->nr_entries = 0;
+
+	smp_text_poke_batch_finish();
+}
+
 /**
  * smp_text_poke_batch_try_add() -- queue a batched live-kernel text poke
  * @addr:	address to patch
@@ -3092,16 +3112,10 @@ static bool text_poke_find_slot(void *addr, int *pos)
 bool __ref smp_text_poke_batch_try_add(void *addr, const void *opcode,
 				       size_t len, const void *emulate)
 {
-	int pos;
-
 	lockdep_assert_held(&text_mutex);
 
-	if (text_poke_array.nr_entries == TEXT_POKE_ARRAY_MAX ||
-	    !text_poke_find_slot(addr, &pos))
-		return false;
-
-	__smp_text_poke_batch_add(addr, opcode, len, emulate, pos);
-	return true;
+	return smp_text_poke_array_try_add(&text_poke_array, addr, opcode,
+					   len, emulate);
 }
 
 /**
@@ -3121,7 +3135,8 @@ void __ref smp_text_poke_batch_add(void *addr, const void *opcode, size_t len, c
 {
 	if (!smp_text_poke_batch_try_add(addr, opcode, len, emulate)) {
 		smp_text_poke_batch_finish();
-		__smp_text_poke_batch_add(addr, opcode, len, emulate, 0);
+		__smp_text_poke_batch_add(&text_poke_array, addr, opcode,
+					  len, emulate, 0);
 	}
 }
 
diff --git a/arch/x86/kernel/static_call.c b/arch/x86/kernel/static_call.c
index bab9406e6d6a..b3419ea2f3c6 100644
--- a/arch/x86/kernel/static_call.c
+++ b/arch/x86/kernel/static_call.c
@@ -72,8 +72,10 @@ asm (".global __static_call_return\n\t"
      "ret; int3\n\t"
      ".size __static_call_return, . - __static_call_return \n\t");
 
-static void __ref __static_call_transform(void *insn, enum insn_type type,
-					  void *func, bool modinit)
+static struct smp_text_poke_array sc_poke_array;
+
+static bool __ref __static_call_transform(void *insn, enum insn_type type,
+					  void *func, bool modinit, bool batch)
 {
 	const void *emulate = NULL;
 	int size = CALL_INSN_SIZE;
@@ -133,13 +135,20 @@ static void __ref __static_call_transform(void *insn, enum insn_type type,
 		break;
 	}
 
-	if (memcmp(insn, code, size) == 0)
-		return;
+	if (!batch && memcmp(insn, code, size) == 0)
+		return true;
+
+	if (system_state == SYSTEM_BOOTING || modinit) {
+		text_poke_early(insn, code, size);
+		return true;
+	}
 
-	if (system_state == SYSTEM_BOOTING || modinit)
-		return text_poke_early(insn, code, size);
+	if (batch)
+		return smp_text_poke_array_try_add(&sc_poke_array, insn, code,
+						   size, emulate);
 
 	smp_text_poke_single(insn, code, size, emulate);
+	return true;
 }
 
 static void __static_call_validate(u8 *insn, bool tail, bool tramp)
@@ -196,18 +205,49 @@ void arch_static_call_transform(void *site, void *tramp, void *func, bool tail)
 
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
 
+bool arch_static_call_transform_queue(void *site, void *tramp, void *func, bool tail)
+{
+	bool queued = true;
+
+	if (system_state == SYSTEM_BOOTING) {
+		arch_static_call_transform(site, tramp, func, tail);
+		return true;
+	}
+
+	if (tramp && !site) {
+		__static_call_validate(tramp, true, true);
+		queued = __static_call_transform(tramp, __sc_insn(!func, true),
+						 func, false, true);
+	}
+
+	if (queued && IS_ENABLED(CONFIG_HAVE_STATIC_CALL_INLINE) && site) {
+		__static_call_validate(site, tail, false);
+		queued = __static_call_transform(site, __sc_insn(!func, tail),
+						 func, false, true);
+	}
+
+	return queued;
+}
+
+void arch_static_call_transform_apply(void)
+{
+	mutex_lock(&text_mutex);
+	smp_text_poke_array_finish(&sc_poke_array);
+	mutex_unlock(&text_mutex);
+}
+
 noinstr void __static_call_update_early(void *tramp, void *func)
 {
 	BUG_ON(system_state != SYSTEM_BOOTING);
@@ -250,7 +290,7 @@ bool __static_call_fixup(void *tramp, u8 op, void *dest)
 
 	mutex_lock(&text_mutex);
 	if (op == RET_INSN_OPCODE || dest == &__x86_return_thunk)
-		__static_call_transform(tramp, RET, NULL, true);
+		__static_call_transform(tramp, RET, NULL, true, false);
 	mutex_unlock(&text_mutex);
 
 	return true;
diff --git a/include/linux/static_call.h b/include/linux/static_call.h
index 78a77a4ae0ea..fc140a71c7af 100644
--- a/include/linux/static_call.h
+++ b/include/linux/static_call.h
@@ -143,6 +143,11 @@
  */
 extern void arch_static_call_transform(void *site, void *tramp, void *func, bool tail);
 
+#ifdef HAVE_STATIC_CALL_BATCH
+bool arch_static_call_transform_queue(void *site, void *tramp, void *func, bool tail);
+void arch_static_call_transform_apply(void);
+#endif
+
 #define STATIC_CALL_TRAMP_ADDR(name) &STATIC_CALL_TRAMP(name)
 
 #else

-- 
2.56.1

