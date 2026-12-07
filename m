From: Lawrence Lin <deduce@gmail.com>
Date: Mon, 07 Dec 2026 01:51:36 -0600
Subject: [PATCH RFC 2/2] module/kallsyms: lazily index core_kallsyms by
 address and name
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-kprobes-mod-kallsyms-poc-v1-2-0964708222f3@gmail.com>
References: <20261207-kprobes-mod-kallsyms-poc-v1-0-0964708222f3@gmail.com>
In-Reply-To: <20261207-kprobes-mod-kallsyms-poc-v1-0-0964708222f3@gmail.com>
To: Naveen N Rao <naveen@kernel.org>, 
 "David S. Miller" <davem@davemloft.net>, 
 Masami Hiramatsu <mhiramat@kernel.org>, 
 Luis Chamberlain <mcgrof@kernel.org>, Petr Pavlu <petr.pavlu@suse.com>, 
 Daniel Gomez <da.gomez@kernel.org>, Sami Tolvanen <samitolvanen@google.com>, 
 Aaron Tomlin <atomlin@atomlin.com>
Cc: linux-kernel@vger.kernel.org, linux-trace-kernel@vger.kernel.org, 
 linux-modules@vger.kernel.org, Lawrence Lin <deduce@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796629894; l=12449;
 i=deduce@gmail.com; s=default; h=from:subject:message-id;
 bh=3qAdngmaZzFgvNRCjZ8e+h7Ey5n2t68Vk5LEsdBzpqI=;
 b=o7vbx8FhRt5NqGMUgUXLsDDvn3G8PojxdHTsaHHW2GtYnlHDHfvORmmJ9aYoUiy/jsa0MK3yD
 VZTxMs6FI+rB9nX9VmJFYXMCj6upZ45xkLz0Pf9q6OY/QAdol9iEB0F
X-Developer-Key: i=deduce@gmail.com; a=ed25519;
 pk=Ws6hmG/zoco3lMoykbeaYjo9S7a6sDddQY8EALjp9cM=
X-Endpoint-Received: by B4 Relay for deduce@gmail.com/default with auth_id=1106
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

find_kallsyms_symbol() and __find_kallsyms_symbol_value() scan
mod->kallsyms->symtab linearly on each lookup. On large modules such as
amdgpu (~70k symbols), registering hundreds of kprobes spends several
seconds in repeated linear scans.

Add an RCU-published struct mod_kallsyms_idx on core_kallsyms holding
u32 index arrays sorted by symbol value and by symbol name (breaking
ties by symtab index to keep first-match behavior). Leave it NULL in
add_kallsyms() so modules whose symbols are never queried pay no sort
time or memory at load.

On the first lookup of a live module's core_kallsyms with more than 64
symbols in task context (with IRQs enabled and not in an oops), queue
a work item to build and publish the index with rcu_assign_pointer().
Subsequent lookups binary search the index under RCU.

In free_module(), cancel any pending work and free the index after
synchronize_rcu() has completed and before free_mod_mem() releases
core_kallsyms.

Signed-off-by: Lawrence Lin <deduce@gmail.com>
---
 include/linux/module.h   |   6 ++
 kernel/module/internal.h |   2 +
 kernel/module/kallsyms.c | 247 ++++++++++++++++++++++++++++++++++++++++++++++-
 kernel/module/main.c     |   2 +
 4 files changed, 256 insertions(+), 1 deletion(-)

diff --git a/include/linux/module.h b/include/linux/module.h
index 76f4f3596477..61c0f9e5dd39 100644
--- a/include/linux/module.h
+++ b/include/linux/module.h
@@ -26,6 +26,7 @@
 #include <linux/rbtree_latch.h>
 #include <linux/tracepoint-defs.h>
 #include <linux/srcu.h>
+#include <linux/workqueue.h>
 #include <linux/static_call_types.h>
 #include <linux/dynamic_debug.h>
 #include <linux/panic.h>
@@ -370,11 +371,14 @@ struct module_memory {
 #define __module_memory_align
 #endif
 
+struct mod_kallsyms_idx;
+
 struct mod_kallsyms {
 	Elf_Sym *symtab;
 	unsigned int num_symtab;
 	char *strtab;
 	char *typetab;
+	struct mod_kallsyms_idx __rcu *idx;
 };
 
 #ifdef CONFIG_LIVEPATCH
@@ -469,6 +473,8 @@ struct module {
 	/* Protected by RCU and/or module_mutex: use rcu_dereference() */
 	struct mod_kallsyms __rcu *kallsyms;
 	struct mod_kallsyms core_kallsyms;
+	atomic_t kallsyms_idx_state;
+	struct work_struct kallsyms_idx_work;
 
 	/* Section attributes */
 	struct module_sect_attrs *sect_attrs;
diff --git a/kernel/module/internal.h b/kernel/module/internal.h
index 061161cc79d9..6f3a7bf928d3 100644
--- a/kernel/module/internal.h
+++ b/kernel/module/internal.h
@@ -356,6 +356,7 @@ static inline void kmemleak_load_module(const struct module *mod,
 void init_build_id(struct module *mod, const struct load_info *info);
 void layout_symtab(struct module *mod, struct load_info *info);
 void add_kallsyms(struct module *mod, const struct load_info *info);
+void module_kallsyms_free_idx(struct module *mod);
 
 static inline bool sect_empty(const Elf_Shdr *sect)
 {
@@ -365,6 +366,7 @@ static inline bool sect_empty(const Elf_Shdr *sect)
 static inline void init_build_id(struct module *mod, const struct load_info *info) { }
 static inline void layout_symtab(struct module *mod, struct load_info *info) { }
 static inline void add_kallsyms(struct module *mod, const struct load_info *info) { }
+static inline void module_kallsyms_free_idx(struct module *mod) { }
 #endif /* CONFIG_KALLSYMS */
 
 #ifdef CONFIG_SYSFS
diff --git a/kernel/module/kallsyms.c b/kernel/module/kallsyms.c
index 1ff8ce857d92..b809b0c736d1 100644
--- a/kernel/module/kallsyms.c
+++ b/kernel/module/kallsyms.c
@@ -10,8 +10,23 @@
 #include <linux/kallsyms.h>
 #include <linux/buildid.h>
 #include <linux/bsearch.h>
+#include <linux/irqflags.h>
+#include <linux/preempt.h>
+#include <linux/printk.h>
+#include <linux/slab.h>
+#include <linux/sort.h>
+#include <linux/workqueue.h>
 #include "internal.h"
 
+#define MOD_KALLSYMS_IDX_THRESHOLD 64
+
+struct mod_kallsyms_idx {
+	unsigned int num_addr;
+	unsigned int num_name;
+	u32 *addr_idx;
+	u32 *name_idx;
+};
+
 /* Lookup exported symbol in given range of kernel_symbols */
 static const struct kernel_symbol *lookup_exported_symbol(const char *name,
 							  const struct kernel_symbol *start,
@@ -172,6 +187,8 @@ void layout_symtab(struct module *mod, struct load_info *info)
  * be appended to the init section.  Later we switch to the cut-down
  * core-only ones.
  */
+static void module_kallsyms_idx_workfn(struct work_struct *work);
+
 void add_kallsyms(struct module *mod, const struct load_info *info)
 {
 	unsigned int i, ndst;
@@ -219,6 +236,11 @@ void add_kallsyms(struct module *mod, const struct load_info *info)
 		strtab_size -= ret + 1;
 	}
 
+	RCU_INIT_POINTER(kallsyms->idx, NULL);
+	RCU_INIT_POINTER(mod->core_kallsyms.idx, NULL);
+	atomic_set(&mod->kallsyms_idx_state, 0);
+	INIT_WORK(&mod->kallsyms_idx_work, module_kallsyms_idx_workfn);
+
 	/* Set up to point into init section. */
 	rcu_assign_pointer(mod->kallsyms, kallsyms);
 	mod->core_kallsyms.num_symtab = ndst;
@@ -244,11 +266,156 @@ void init_build_id(struct module *mod, const struct load_info *info)
 }
 #endif
 
-static const char *kallsyms_symbol_name(struct mod_kallsyms *kallsyms, unsigned int symnum)
+static const char *kallsyms_symbol_name(const struct mod_kallsyms *kallsyms,
+					unsigned int symnum)
 {
 	return kallsyms->strtab + kallsyms->symtab[symnum].st_name;
 }
 
+static int mod_ksym_addr_cmp(const void *a, const void *b, const void *priv)
+{
+	const struct mod_kallsyms *ks = priv;
+	u32 ia = *(const u32 *)a;
+	u32 ib = *(const u32 *)b;
+	unsigned long va = kallsyms_symbol_value(&ks->symtab[ia]);
+	unsigned long vb = kallsyms_symbol_value(&ks->symtab[ib]);
+
+	if (va < vb)
+		return -1;
+	if (va > vb)
+		return 1;
+	if (ia < ib)
+		return -1;
+	return ia > ib;
+}
+
+static int mod_ksym_name_cmp(const void *a, const void *b, const void *priv)
+{
+	const struct mod_kallsyms *ks = priv;
+	u32 ia = *(const u32 *)a;
+	u32 ib = *(const u32 *)b;
+	int ret = strcmp(kallsyms_symbol_name(ks, ia), kallsyms_symbol_name(ks, ib));
+
+	if (ret)
+		return ret;
+	if (ia < ib)
+		return -1;
+	return ia > ib;
+}
+
+static void module_kallsyms_idx_workfn(struct work_struct *work)
+{
+	struct module *mod = container_of(work, struct module, kallsyms_idx_work);
+	struct mod_kallsyms *ks = &mod->core_kallsyms;
+	struct mod_kallsyms_idx *idx;
+	unsigned int n_addr = 0, n_name = 0;
+	unsigned int i, ai = 0, ni = 0;
+
+	idx = kzalloc_obj(*idx, GFP_KERNEL);
+	if (!idx) {
+		atomic_set(&mod->kallsyms_idx_state, 2);
+		return;
+	}
+
+	for (i = 0; i < ks->num_symtab; i++) {
+		const Elf_Sym *sym = &ks->symtab[i];
+		const char *name;
+
+		if (sym->st_shndx == SHN_UNDEF)
+			continue;
+
+		n_name++;
+		if (i == 0)
+			continue;
+
+		name = kallsyms_symbol_name(ks, i);
+		if (*name != '\0' && !is_ignored_kernel_symbol(name))
+			n_addr++;
+	}
+
+	if (n_addr) {
+		idx->addr_idx = kvcalloc(n_addr, sizeof(*idx->addr_idx), GFP_KERNEL);
+		if (!idx->addr_idx)
+			goto err_free;
+	}
+
+	if (n_name) {
+		idx->name_idx = kvcalloc(n_name, sizeof(*idx->name_idx), GFP_KERNEL);
+		if (!idx->name_idx)
+			goto err_free;
+	}
+
+	for (i = 0; i < ks->num_symtab; i++) {
+		const Elf_Sym *sym = &ks->symtab[i];
+		const char *name;
+
+		if (sym->st_shndx == SHN_UNDEF)
+			continue;
+
+		idx->name_idx[ni++] = i;
+		if (i == 0)
+			continue;
+
+		name = kallsyms_symbol_name(ks, i);
+		if (*name != '\0' && !is_ignored_kernel_symbol(name))
+			idx->addr_idx[ai++] = i;
+	}
+
+	idx->num_addr = ai;
+	idx->num_name = ni;
+
+	if (ai > 1)
+		sort_r(idx->addr_idx, ai, sizeof(*idx->addr_idx),
+		       mod_ksym_addr_cmp, NULL, ks);
+	if (ni > 1)
+		sort_r(idx->name_idx, ni, sizeof(*idx->name_idx),
+		       mod_ksym_name_cmp, NULL, ks);
+
+	rcu_assign_pointer(ks->idx, idx);
+	atomic_set(&mod->kallsyms_idx_state, 2);
+	return;
+
+err_free:
+	kvfree(idx->addr_idx);
+	kvfree(idx->name_idx);
+	kfree(idx);
+	atomic_set(&mod->kallsyms_idx_state, 2);
+}
+
+static void module_kallsyms_maybe_index(struct module *mod,
+					struct mod_kallsyms *ks)
+{
+	if (ks != &mod->core_kallsyms ||
+	    ks->num_symtab <= MOD_KALLSYMS_IDX_THRESHOLD)
+		return;
+
+	if (!in_task() || irqs_disabled() || oops_in_progress ||
+	    READ_ONCE(mod->state) != MODULE_STATE_LIVE)
+		return;
+
+	if (atomic_read(&mod->kallsyms_idx_state) != 0)
+		return;
+
+	if (atomic_cmpxchg(&mod->kallsyms_idx_state, 0, 1) == 0)
+		schedule_work(&mod->kallsyms_idx_work);
+}
+
+void module_kallsyms_free_idx(struct module *mod)
+{
+	struct mod_kallsyms_idx *idx;
+
+	if (atomic_read(&mod->kallsyms_idx_state) != 0)
+		cancel_work_sync(&mod->kallsyms_idx_work);
+
+	idx = rcu_dereference_raw(mod->core_kallsyms.idx);
+	if (idx) {
+		RCU_INIT_POINTER(mod->core_kallsyms.idx, NULL);
+		kvfree(idx->addr_idx);
+		kvfree(idx->name_idx);
+		kfree(idx);
+	}
+}
+
 /*
  * Given a module and address, find the corresponding symbol and return its name
  * while providing its size and offset if needed.
@@ -261,6 +428,7 @@ static const char *find_kallsyms_symbol(struct module *mod,
 	unsigned int i, best = 0;
 	unsigned long nextval, bestval;
 	struct mod_kallsyms *kallsyms = rcu_dereference(mod->kallsyms);
+	struct mod_kallsyms_idx *idx;
 	struct module_memory *mod_mem = NULL;
 
 	for_each_mod_mem_type(type) {
@@ -281,6 +449,57 @@ static const char *find_kallsyms_symbol(struct module *mod,
 	nextval = (unsigned long)mod_mem->base + mod_mem->size;
 	bestval = (unsigned long)mod_mem->base - 1;
 
+	idx = rcu_dereference(kallsyms->idx);
+	if (idx) {
+		unsigned int lo = 0, hi = idx->num_addr;
+		unsigned int pos, l, r;
+
+		while (lo < hi) {
+			unsigned int mid = lo + (hi - lo) / 2;
+			unsigned long thisval =
+				kallsyms_symbol_value(&kallsyms->symtab[idx->addr_idx[mid]]);
+
+			if (thisval <= addr)
+				lo = mid + 1;
+			else
+				hi = mid;
+		}
+
+		if (!lo)
+			return NULL;
+
+		pos = lo - 1;
+		bestval = kallsyms_symbol_value(&kallsyms->symtab[idx->addr_idx[pos]]);
+		if (bestval < (unsigned long)mod_mem->base)
+			return NULL;
+
+		/* Keep the smallest symbol index on address ties, matching linear scan. */
+		l = 0;
+		r = pos;
+		while (l < r) {
+			unsigned int m = l + (r - l) / 2;
+			unsigned long mval =
+				kallsyms_symbol_value(&kallsyms->symtab[idx->addr_idx[m]]);
+
+			if (mval < bestval)
+				l = m + 1;
+			else
+				r = m;
+		}
+		best = idx->addr_idx[l];
+
+		if (lo < idx->num_addr) {
+			unsigned long cand =
+				kallsyms_symbol_value(&kallsyms->symtab[idx->addr_idx[lo]]);
+
+			if (cand < nextval)
+				nextval = cand;
+		}
+		goto found;
+	}
+
+	module_kallsyms_maybe_index(mod, kallsyms);
+
 	/*
 	 * Scan for closest preceding symbol, and next symbol. (ELF
 	 * starts real symbols at 1).
@@ -311,6 +530,8 @@ static const char *find_kallsyms_symbol(struct module *mod,
 	if (!best)
 		return NULL;
 
+found:
+
 	if (size)
 		*size = nextval - bestval;
 	if (offset)
@@ -411,6 +632,30 @@ static unsigned long __find_kallsyms_symbol_value(struct module *mod, const char
 {
 	unsigned int i;
 	struct mod_kallsyms *kallsyms = rcu_dereference(mod->kallsyms);
+	struct mod_kallsyms_idx *idx;
+
+	idx = rcu_dereference(kallsyms->idx);
+	if (idx) {
+		unsigned int lo = 0, hi = idx->num_name;
+
+		while (lo < hi) {
+			unsigned int mid = lo + (hi - lo) / 2;
+			const char *sname = kallsyms_symbol_name(kallsyms, idx->name_idx[mid]);
+
+			if (strcmp(sname, name) < 0)
+				lo = mid + 1;
+			else
+				hi = mid;
+		}
+
+		if (lo < idx->num_name &&
+		    strcmp(kallsyms_symbol_name(kallsyms, idx->name_idx[lo]), name) == 0)
+			return kallsyms_symbol_value(&kallsyms->symtab[idx->name_idx[lo]]);
+
+		return 0;
+	}
+
+	module_kallsyms_maybe_index(mod, kallsyms);
 
 	for (i = 0; i < kallsyms->num_symtab; i++) {
 		const Elf_Sym *sym = &kallsyms->symtab[i];
diff --git a/kernel/module/main.c b/kernel/module/main.c
index 34e0204ea37c..deb2e819bd79 100644
--- a/kernel/module/main.c
+++ b/kernel/module/main.c
@@ -1468,6 +1468,8 @@ static void free_module(struct module *mod)
 		       mod->name);
 	mutex_unlock(&module_mutex);
 
+	module_kallsyms_free_idx(mod);
+
 	/* This may be empty, but that's OK */
 	module_arch_freeing_init(mod);
 	percpu_modfree(mod);

-- 
2.56.0

