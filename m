From: Jim Cromie <jim.cromie@gmail.com>
Date: Fri, 11 Dec 2026 10:06:54 -0700
Subject: [PATCH v5 2/5] x86/jump_label: Sync
 arch_jump_label_transform_queue() with batch limit
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-jump-batch-261128-v5-2-7a54acde2ffa@gmail.com>
References: <20261211-jump-batch-261128-v5-0-7a54acde2ffa@gmail.com>
In-Reply-To: <20261211-jump-batch-261128-v5-0-7a54acde2ffa@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797008827; l=5116;
 i=jim.cromie@gmail.com; s=20260203; h=from:subject:message-id;
 bh=C7M/BQUaf+etVcvpUQQn5o1cPsKnu0wBQS+Mtr4t5ds=;
 b=x9ROk5V/s6OID2SqyseS7PEON0B2Zar6DcDB3+xLGfVhBo2nZsoRcmfNwlLRFHD7gStdMfxph
 fOoE2pMKBwPAh/A8j64ug776dYaRhmx/glKGRGZH6Ezdux5+OUMIUXv
X-Developer-Key: i=jim.cromie@gmail.com; a=ed25519;
 pk=C6E5ODlPQo7ZBynATXH9wg7K6HxP0pIXyf4s38Qw0XE=
X-Endpoint-Received: by B4 Relay for jim.cromie@gmail.com/20260203 with auth_id=958
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

__jump_label_update() expects arch_jump_label_transform_queue() to
return false when the arch batch cannot accept another poke, so it can
apply the pending batch and start fresh. On x86,
arch_jump_label_transform_queue() currently calls
smp_text_poke_batch_add(), which silently flushes on full or duplicate
slots and unconditionally returns true.

In the next patch, jump_label adds its own 256-key producer queue
(jump_label_queue) feeding x86's 256-site consumer queue
(text_poke_array). When the consumer hits a boundary first (multi-site
keys or a duplicate address) and flushes silently without returning
false, jump_label_queue never sees the boundary, hits its own 256-key
limit out of phase mid-batch (causing extra flushes and IPIs), and
delays releasing -1 -> 1 on already-patched keys.

1. Split smp_text_poke_batch_try_add() out of smp_text_poke_batch_add(),
   returning false without flushing when text_poke_array is full or addr
   is already queued, and keep smp_text_poke_batch_add() as the
   auto-flushing wrapper for callers such as ftrace_replace_code().

2. Switch x86's arch_jump_label_transform_queue() from
   smp_text_poke_batch_add() to smp_text_poke_batch_try_add() and return
   its result so __jump_label_update() flushes and starts a fresh batch
   on boundary hits.

Signed-off-by: Jim Cromie <jim.cromie@gmail.com>
---
 arch/x86/include/asm/text-patching.h |  1 +
 arch/x86/kernel/alternative.c        | 37 ++++++++++++++++++++++++++++++------
 arch/x86/kernel/jump_label.c         |  6 ++++--
 3 files changed, 36 insertions(+), 8 deletions(-)

diff --git a/arch/x86/include/asm/text-patching.h b/arch/x86/include/asm/text-patching.h
index ea09381070e8..de43b5266867 100644
--- a/arch/x86/include/asm/text-patching.h
+++ b/arch/x86/include/asm/text-patching.h
@@ -41,6 +41,7 @@ extern void *text_poke_set(void *addr, int c, size_t len);
 extern int smp_text_poke_int3_handler(struct pt_regs *regs);
 extern void smp_text_poke_single(void *addr, const void *opcode, size_t len, const void *emulate);
 
+bool smp_text_poke_batch_try_add(void *addr, const void *opcode, size_t len, const void *emulate);
 extern void smp_text_poke_batch_add(void *addr, const void *opcode, size_t len, const void *emulate);
 extern void smp_text_poke_batch_finish(void);
 
diff --git a/arch/x86/kernel/alternative.c b/arch/x86/kernel/alternative.c
index c837678f379f..37bda9cadb69 100644
--- a/arch/x86/kernel/alternative.c
+++ b/arch/x86/kernel/alternative.c
@@ -3075,6 +3075,35 @@ static bool text_poke_find_slot(void *addr, int *pos)
 	return true;
 }
 
+/**
+ * smp_text_poke_batch_try_add() -- queue a batched live-kernel text poke
+ * @addr:	address to patch
+ * @opcode:	opcode of new instruction
+ * @len:	length to copy
+ * @emulate:	instruction to be emulated
+ *
+ * Queue a patching request in sorted position for execution on the next
+ * smp_text_poke_batch_finish() call without finish()ing an existing batch.
+ * The caller must hold @text_mutex.
+ *
+ * Return: true if queued, or false if the batch is full or @addr is already
+ * queued.
+ */
+bool __ref smp_text_poke_batch_try_add(void *addr, const void *opcode,
+				       size_t len, const void *emulate)
+{
+	int pos;
+
+	lockdep_assert_held(&text_mutex);
+
+	if (text_poke_array.nr_entries == TEXT_POKE_ARRAY_MAX ||
+	    !text_poke_find_slot(addr, &pos))
+		return false;
+
+	__smp_text_poke_batch_add(addr, opcode, len, emulate, pos);
+	return true;
+}
+
 /**
  * smp_text_poke_batch_add() -- update instruction on live kernel on SMP, batched
  * @addr:	address to patch
@@ -3090,14 +3119,10 @@ static bool text_poke_find_slot(void *addr, int *pos)
  */
 void __ref smp_text_poke_batch_add(void *addr, const void *opcode, size_t len, const void *emulate)
 {
-	int pos = 0;
-
-	if (text_poke_array.nr_entries == TEXT_POKE_ARRAY_MAX ||
-	    !text_poke_find_slot(addr, &pos)) {
+	if (!smp_text_poke_batch_try_add(addr, opcode, len, emulate)) {
 		smp_text_poke_batch_finish();
-		pos = 0;
+		__smp_text_poke_batch_add(addr, opcode, len, emulate, 0);
 	}
-	__smp_text_poke_batch_add(addr, opcode, len, emulate, pos);
 }
 
 /**
diff --git a/arch/x86/kernel/jump_label.c b/arch/x86/kernel/jump_label.c
index a7949a54a0ff..4a7daea5ce6e 100644
--- a/arch/x86/kernel/jump_label.c
+++ b/arch/x86/kernel/jump_label.c
@@ -124,6 +124,7 @@ bool arch_jump_label_transform_queue(struct jump_entry *entry,
 				     enum jump_label_type type)
 {
 	struct jump_label_patch jlp;
+	bool queued;
 
 	if (system_state == SYSTEM_BOOTING) {
 		/*
@@ -135,9 +136,10 @@ bool arch_jump_label_transform_queue(struct jump_entry *entry,
 
 	mutex_lock(&text_mutex);
 	jlp = __jump_label_patch(entry, type);
-	smp_text_poke_batch_add((void *)jump_entry_code(entry), jlp.code, jlp.size, NULL);
+	queued = smp_text_poke_batch_try_add((void *)jump_entry_code(entry),
+					     jlp.code, jlp.size, NULL);
 	mutex_unlock(&text_mutex);
-	return true;
+	return queued;
 }
 
 void arch_jump_label_transform_apply(void)

-- 
2.56.1

