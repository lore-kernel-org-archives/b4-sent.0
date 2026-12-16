From: Jim Cromie <jim.cromie@gmail.com>
Date: Wed, 16 Dec 2026 13:19:51 -0700
Subject: [PATCH RFC v3 1/6] x86/static_call: Add
 arch_static_call_transform_queue() and apply()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-tracepoint-batch-v3-1-ec68132b0a41@gmail.com>
References: <20261216-tracepoint-batch-v3-0-ec68132b0a41@gmail.com>
In-Reply-To: <20261216-tracepoint-batch-v3-0-ec68132b0a41@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797452396; l=20682;
 i=jim.cromie@gmail.com; s=20260203; h=from:subject:message-id;
 bh=7Dllku907OasGCGO7ahKFKPSnrsGXLe5XYdq2casY94=;
 b=uHyMPDlApFPkwD24Qtnka03mWwoLYaYckXcUSEq7oglVG/tlAnNGKHHBkBD+bEo/DYT46CCLQ
 8qufqnjkjytDcVrjaqPcXPHCbOol4seDHW3RhXlO7DSSlvLBKn1SUN9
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

3. Add a batch flag to __static_call_transform() that elides live-text
   memcmp() no-ops unless already queued in sc_poke_array, and queues
   pokes into sc_poke_array via smp_text_poke_array_try_add().

4. Implement arch_static_call_transform_queue() (falling back to
   arch_static_call_transform() while SYSTEM_BOOTING) and
   arch_static_call_transform_apply() via smp_text_poke_array_finish()
   under text_mutex.

NB: sc_poke_array duplicates text_poke_array's 4KB buffer because
arch_jump_label_transform_queue() drops text_mutex between queue() and
apply() while holding jump_label_mutex. Sharing a single text_poke_array
instead would require holding text_mutex (or a batch lock) across both
static_key_batch and static_call_batch.

Signed-off-by: Jim Cromie <jim.cromie@gmail.com>
---
 arch/x86/include/asm/static_call.h   |   4 +
 arch/x86/include/asm/text-patching.h |  27 ++++++
 arch/x86/kernel/alternative.c        | 176 ++++++++++++++++++++++-------------
 arch/x86/kernel/static_call.c        |  82 ++++++++++++++--
 include/linux/static_call.h          |   4 +
 5 files changed, 217 insertions(+), 76 deletions(-)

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
index de43b5266867..63fc72260798 100644
--- a/arch/x86/include/asm/text-patching.h
+++ b/arch/x86/include/asm/text-patching.h
@@ -13,6 +13,29 @@
  */
 #define TEXT_POKE_MAX_OPCODE_SIZE	5
 
+/*
+ * NOTE: crazy scheme to allow patching Jcc.d32 but not increase the size of
+ * this thing. When len == 6 everything is prefixed with 0x0f and we map
+ * opcode to Jcc.d8, using len to distinguish.
+ */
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
@@ -42,6 +65,10 @@ extern int smp_text_poke_int3_handler(struct pt_regs *regs);
 extern void smp_text_poke_single(void *addr, const void *opcode, size_t len, const void *emulate);
 
 bool smp_text_poke_batch_try_add(void *addr, const void *opcode, size_t len, const void *emulate);
+bool smp_text_poke_array_queued(const struct smp_text_poke_array *arr, void *addr);
+bool smp_text_poke_array_try_add(struct smp_text_poke_array *arr, void *addr,
+				 const void *opcode, size_t len, const void *emulate);
+void smp_text_poke_array_finish(struct smp_text_poke_array *arr);
 extern void smp_text_poke_batch_add(void *addr, const void *opcode, size_t len, const void *emulate);
 extern void smp_text_poke_batch_finish(void);
 
diff --git a/arch/x86/kernel/alternative.c b/arch/x86/kernel/alternative.c
index 37bda9cadb69..62c679f68602 100644
--- a/arch/x86/kernel/alternative.c
+++ b/arch/x86/kernel/alternative.c
@@ -2642,28 +2642,8 @@ void smp_text_poke_sync_each_cpu(void)
 	on_each_cpu(do_sync_core, NULL, 1);
 }
 
-/*
- * NOTE: crazy scheme to allow patching Jcc.d32 but not increase the size of
- * this thing. When len == 6 everything is prefixed with 0x0f and we map
- * opcode to Jcc.d8, using len to distinguish.
- */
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
+static struct smp_text_poke_array *active_poke_array = &text_poke_array;
 
 static DEFINE_PER_CPU(atomic_t, text_poke_array_refs);
 
@@ -2706,6 +2686,7 @@ static __always_inline int patch_cmp(const void *tpl_a, const void *tpl_b)
 
 noinstr int smp_text_poke_int3_handler(struct pt_regs *regs)
 {
+	struct smp_text_poke_array *arr;
 	struct smp_text_poke_loc *tpl;
 	int ret = 0;
 	void *ip;
@@ -2734,14 +2715,15 @@ noinstr int smp_text_poke_int3_handler(struct pt_regs *regs)
 	/*
 	 * Skip the binary search if there is a single member in the vector.
 	 */
-	if (unlikely(text_poke_array.nr_entries > 1)) {
-		tpl = __inline_bsearch(ip, text_poke_array.vec, text_poke_array.nr_entries,
+	arr = READ_ONCE(active_poke_array);
+	if (unlikely(arr->nr_entries > 1)) {
+		tpl = __inline_bsearch(ip, arr->vec, arr->nr_entries,
 				      sizeof(struct smp_text_poke_loc),
 				      patch_cmp);
 		if (!tpl)
 			goto out_put;
 	} else {
-		tpl = text_poke_array.vec;
+		tpl = arr->vec;
 		if (text_poke_addr(tpl) != ip)
 			goto out_put;
 	}
@@ -2807,17 +2789,27 @@ noinstr int smp_text_poke_int3_handler(struct pt_regs *regs)
  *		  replacing opcode
  *	- SMP sync all CPUs
  */
-void smp_text_poke_batch_finish(void)
+/**
+ * smp_text_poke_array_finish() -- apply a caller-owned text-poke array
+ * @arr:	caller-owned poke array to patch and reset
+ *
+ * Executes the 3-phase INT3 live-patching sequence directly on @arr without
+ * touching the global @text_poke_array. The caller must hold @text_mutex and
+ * externally serialize access to @arr.
+ */
+void smp_text_poke_array_finish(struct smp_text_poke_array *arr)
 {
 	unsigned char int3 = INT3_INSN_OPCODE;
 	unsigned int i;
 	int do_sync;
 
-	if (!text_poke_array.nr_entries)
+	if (!arr->nr_entries)
 		return;
 
 	lockdep_assert_held(&text_mutex);
 
+	WRITE_ONCE(active_poke_array, arr);
+
 	/*
 	 * Corresponds to the implicit memory barrier in try_get_text_poke_array() to
 	 * ensure reading a non-zero refcount provides up to date text_poke_array data.
@@ -2844,9 +2836,9 @@ void smp_text_poke_batch_finish(void)
 	/*
 	 * First step: add a INT3 trap to the address that will be patched.
 	 */
-	for (i = 0; i < text_poke_array.nr_entries; i++) {
-		text_poke_array.vec[i].old = *(u8 *)text_poke_addr(&text_poke_array.vec[i]);
-		text_poke(text_poke_addr(&text_poke_array.vec[i]), &int3, INT3_INSN_SIZE);
+	for (i = 0; i < arr->nr_entries; i++) {
+		arr->vec[i].old = *(u8 *)text_poke_addr(&arr->vec[i]);
+		text_poke(text_poke_addr(&arr->vec[i]), &int3, INT3_INSN_SIZE);
 	}
 
 	smp_text_poke_sync_each_cpu();
@@ -2854,15 +2846,15 @@ void smp_text_poke_batch_finish(void)
 	/*
 	 * Second step: update all but the first byte of the patched range.
 	 */
-	for (do_sync = 0, i = 0; i < text_poke_array.nr_entries; i++) {
-		u8 old[TEXT_POKE_MAX_OPCODE_SIZE+1] = { text_poke_array.vec[i].old, };
+	for (do_sync = 0, i = 0; i < arr->nr_entries; i++) {
+		u8 old[TEXT_POKE_MAX_OPCODE_SIZE+1] = { arr->vec[i].old, };
 		u8 _new[TEXT_POKE_MAX_OPCODE_SIZE+1];
-		const u8 *new = text_poke_array.vec[i].text;
-		int len = text_poke_array.vec[i].len;
+		const u8 *new = arr->vec[i].text;
+		int len = arr->vec[i].len;
 
 		if (len - INT3_INSN_SIZE > 0) {
 			memcpy(old + INT3_INSN_SIZE,
-			       text_poke_addr(&text_poke_array.vec[i]) + INT3_INSN_SIZE,
+			       text_poke_addr(&arr->vec[i]) + INT3_INSN_SIZE,
 			       len - INT3_INSN_SIZE);
 
 			if (len == 6) {
@@ -2871,7 +2863,7 @@ void smp_text_poke_batch_finish(void)
 				new = _new;
 			}
 
-			text_poke(text_poke_addr(&text_poke_array.vec[i]) + INT3_INSN_SIZE,
+			text_poke(text_poke_addr(&arr->vec[i]) + INT3_INSN_SIZE,
 				  new + INT3_INSN_SIZE,
 				  len - INT3_INSN_SIZE);
 
@@ -2902,7 +2894,7 @@ void smp_text_poke_batch_finish(void)
 		 * The old instruction is recorded so that the event can be
 		 * processed forwards or backwards.
 		 */
-		perf_event_text_poke(text_poke_addr(&text_poke_array.vec[i]), old, len, new, len);
+		perf_event_text_poke(text_poke_addr(&arr->vec[i]), old, len, new, len);
 	}
 
 	if (do_sync) {
@@ -2918,16 +2910,16 @@ void smp_text_poke_batch_finish(void)
 	 * Third step: replace the first byte (INT3) by the first byte of the
 	 * replacing opcode.
 	 */
-	for (do_sync = 0, i = 0; i < text_poke_array.nr_entries; i++) {
-		u8 byte = text_poke_array.vec[i].text[0];
+	for (do_sync = 0, i = 0; i < arr->nr_entries; i++) {
+		u8 byte = arr->vec[i].text[0];
 
-		if (text_poke_array.vec[i].len == 6)
+		if (arr->vec[i].len == 6)
 			byte = 0x0f;
 
 		if (byte == INT3_INSN_OPCODE)
 			continue;
 
-		text_poke(text_poke_addr(&text_poke_array.vec[i]), &byte, INT3_INSN_SIZE);
+		text_poke(text_poke_addr(&arr->vec[i]), &byte, INT3_INSN_SIZE);
 		do_sync++;
 	}
 
@@ -2952,20 +2944,28 @@ void smp_text_poke_batch_finish(void)
 	}
 
 	/* They are all completed: */
-	text_poke_array.nr_entries = 0;
+	arr->nr_entries = 0;
+	WRITE_ONCE(active_poke_array, &text_poke_array);
 }
 
-static void __smp_text_poke_batch_add(void *addr, const void *opcode, size_t len, const void *emulate, int pos)
+void smp_text_poke_batch_finish(void)
+{
+	smp_text_poke_array_finish(&text_poke_array);
+}
+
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
@@ -3037,44 +3037,91 @@ static void __smp_text_poke_batch_add(void *addr, const void *opcode, size_t len
 }
 
 /**
- * text_poke_find_slot() -- find sorted insertion index for @addr in vec[]
+ * text_poke_find_slot() -- find sorted insertion index for @addr in @arr->vec[]
+ * @arr:	poke array to search
  * @addr:	address to patch
- * @pos:	output insertion index in text_poke_array.vec[]
+ * @pos:	output insertion index in @arr->vec[]
  *
- * smp_text_poke_int3_handler() binary-searches text_poke_array.vec[], so
- * entries must stay strictly sorted with no duplicates. Append at nr_entries
- * when @addr exceeds the tail entry; otherwise binary-search vec[].
+ * smp_text_poke_int3_handler() binary-searches @arr->vec[], so entries must
+ * stay strictly sorted with no duplicates. Append at nr_entries when @addr
+ * exceeds the tail entry; otherwise binary-search @arr->vec[].
  *
  * Return: true with *@pos set if @addr is not yet queued, or false if @addr
- * is already in vec[] (caller must finish() the current batch first).
+ * is already in @arr->vec[] (caller must finish() the current batch first).
  */
-static bool text_poke_find_slot(void *addr, int *pos)
+static bool text_poke_find_slot(const struct smp_text_poke_array *arr,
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
 
+/**
+ * smp_text_poke_array_queued() -- check whether @addr is staged in @arr
+ * @arr:	caller-owned poke array
+ * @addr:	address to check
+ *
+ * The caller must externally serialize access to @arr.
+ *
+ * Return: true if @addr is already present in @arr->vec[], false otherwise.
+ */
+bool smp_text_poke_array_queued(const struct smp_text_poke_array *arr, void *addr)
+{
+	int pos;
+
+	return !text_poke_find_slot(arr, addr, &pos);
+}
+
+/**
+ * smp_text_poke_array_try_add() -- queue a batched text poke into @arr
+ * @arr:	caller-owned poke array
+ * @addr:	address to patch
+ * @opcode:	opcode of new instruction
+ * @len:	length to copy
+ * @emulate:	instruction to be emulated
+ *
+ * Queue a patching request in sorted position in @arr for execution on the
+ * next smp_text_poke_array_finish() call. The caller must externally
+ * serialize access to @arr.
+ *
+ * Return: true if queued, or false if @arr is full or @addr is already
+ * queued.
+ */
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
 /**
  * smp_text_poke_batch_try_add() -- queue a batched live-kernel text poke
  * @addr:	address to patch
@@ -3092,16 +3139,10 @@ static bool text_poke_find_slot(void *addr, int *pos)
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
@@ -3121,7 +3162,8 @@ void __ref smp_text_poke_batch_add(void *addr, const void *opcode, size_t len, c
 {
 	if (!smp_text_poke_batch_try_add(addr, opcode, len, emulate)) {
 		smp_text_poke_batch_finish();
-		__smp_text_poke_batch_add(addr, opcode, len, emulate, 0);
+		__smp_text_poke_batch_add(&text_poke_array, addr, opcode,
+					  len, emulate, 0);
 	}
 }
 
diff --git a/arch/x86/kernel/static_call.c b/arch/x86/kernel/static_call.c
index bab9406e6d6a..dfc3f0dc0fd0 100644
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
@@ -133,13 +135,21 @@ static void __ref __static_call_transform(void *insn, enum insn_type type,
 		break;
 	}
 
-	if (memcmp(insn, code, size) == 0)
-		return;
+	if ((!batch || !smp_text_poke_array_queued(&sc_poke_array, insn)) &&
+	    memcmp(insn, code, size) == 0)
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
@@ -196,18 +206,72 @@ void arch_static_call_transform(void *site, void *tramp, void *func, bool tail)
 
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
 
+/**
+ * arch_static_call_transform_queue() - queue a static_call text patch
+ * @site:	inline callsite address (or NULL for trampoline-only)
+ * @tramp:	trampoline address (or NULL)
+ * @func:	target function (or NULL for NOP/RET)
+ * @tail:	true for tail-call sites
+ *
+ * Stages the patch into @sc_poke_array under @text_mutex without flushing.
+ * Callers must externally serialize @sc_poke_array (via @static_call_mutex)
+ * across queue and apply calls.
+ *
+ * Return: true if queued (or handled synchronously during SYSTEM_BOOTING),
+ * false if @sc_poke_array is full or an address is already queued.
+ */
+bool arch_static_call_transform_queue(void *site, void *tramp, void *func, bool tail)
+{
+	bool queued = true;
+
+	if (system_state == SYSTEM_BOOTING) {
+		arch_static_call_transform(site, tramp, func, tail);
+		return true;
+	}
+
+	mutex_lock(&text_mutex);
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
+	mutex_unlock(&text_mutex);
+	return queued;
+}
+
+/**
+ * arch_static_call_transform_apply() - apply queued static_call patches
+ *
+ * Acquires @text_mutex and flushes @sc_poke_array via
+ * smp_text_poke_array_finish(). Callers must hold @static_call_mutex.
+ */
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
@@ -250,7 +314,7 @@ bool __static_call_fixup(void *tramp, u8 op, void *dest)
 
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

