From: Lawrence Lin <deduce@gmail.com>
Date: Sun, 27 Dec 2026 00:47:49 -0600
Subject: [PATCH RFC v2 1/2] scripts/sorttable: Generate symbol hints for
 module ftrace call sites
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-ftrace-mod-weak-rfc2-v2-1-07fc86074f69@gmail.com>
References: <20261227-ftrace-mod-weak-rfc2-v2-0-07fc86074f69@gmail.com>
In-Reply-To: <20261227-ftrace-mod-weak-rfc2-v2-0-07fc86074f69@gmail.com>
To: Steven Rostedt <rostedt@goodmis.org>, 
 Masami Hiramatsu <mhiramat@kernel.org>, 
 Mathieu Desnoyers <mathieu.desnoyers@efficios.com>, 
 Nathan Chancellor <nathan@kernel.org>, Nicolas Schier <nsc@kernel.org>, 
 Mark Rutland <mark.rutland@arm.com>, Luis Chamberlain <mcgrof@kernel.org>, 
 Petr Pavlu <petr.pavlu@suse.com>, Daniel Gomez <da.gomez@kernel.org>, 
 Sami Tolvanen <samitolvanen@google.com>, Aaron Tomlin <atomlin@atomlin.com>
Cc: linux-kernel@vger.kernel.org, linux-trace-kernel@vger.kernel.org, 
 linux-kbuild@vger.kernel.org, linux-modules@vger.kernel.org, 
 Lawrence Lin <deduce@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798354069; l=7245;
 i=deduce@gmail.com; s=default; h=from:subject:message-id;
 bh=5PvsO2dT8YlrOKLBGiy5eZGi2j7zelXE3KJGtVu8rkc=;
 b=vPzFjX1ptaGztFWGjb+fP7t+5sdRrZdtobpAtEMarXYyHcwO1J0yVZEZlRZB2ley+SjhKQa4P
 FXZsyaf7riwDgG8/B6wiDdfYC/5To1gaHTwtW6eMYKUeXUvbpCrxyBp
X-Developer-Key: i=deduce@gmail.com; a=ed25519;
 pk=Ws6hmG/zoco3lMoykbeaYjo9S7a6sDddQY8EALjp9cM=
X-Endpoint-Received: by B4 Relay for deduce@gmail.com/default with auth_id=1106
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The module ftrace validator sorts a copy of the loaded symbol addresses
before it can validate individual records. At module build time the
symbol table already identifies most call sites directly.

Add an x86-64 prototype mode to sorttable which emits an STT_FUNC ordinal
for each __mcount_loc entry. A zero ordinal requests full validation.
Store the table in a non-allocated .ftrace_sites section after final
module linking. The section does not require relocations.

Count only function symbols so removing debug, file and section symbols
does not invalidate the hints. Removing local function symbols can still
change the ordinals, so a consumer must check each hint against the
loaded symbol address before using it.

Keep the feature optional. Other architectures and module formats
continue using the existing validation.

This RFC prototype was developed with OpenAI Codex assistance. The
assistant generated the implementation and local verification scripts.

Link: https://lore.kernel.org/all/20261215155952.40471032@gandalf.local.home/
Signed-off-by: Lawrence Lin <deduce@gmail.com>
---
 kernel/trace/Kconfig      |  10 ++++
 scripts/Makefile.modfinal |   9 ++++
 scripts/sorttable.c       | 126 ++++++++++++++++++++++++++++++++++++++++++++++
 3 files changed, 145 insertions(+)

diff --git a/kernel/trace/Kconfig b/kernel/trace/Kconfig
index a940dbe551b3..b0b62147bb2e 100644
--- a/kernel/trace/Kconfig
+++ b/kernel/trace/Kconfig
@@ -134,6 +134,16 @@ config BUILDTIME_MCOUNT_SORT
        help
          Sort the mcount_loc section at build time.
 
+config FTRACE_MODULE_HINTS
+	bool "Generate symbol hints for module ftrace call sites"
+	depends on X86_64 && HAVE_FENTRY && MODULES && KALLSYMS
+	depends on BUILDTIME_MCOUNT_SORT && BUILDTIME_TABLE_SORT
+	help
+	  Add four bytes per ftrace call site to the module file. These
+	  hints let ftrace validate most records without sorting the
+	  module symbol table at load time. They are discarded after load.
+	  Modules without usable hints still use normal symbol lookup.
+
 config TRACER_MAX_TRACE
 	bool
 	select TRACER_SNAPSHOT
diff --git a/scripts/Makefile.modfinal b/scripts/Makefile.modfinal
index 458b56620ce7..9d0df3d4a740 100644
--- a/scripts/Makefile.modfinal
+++ b/scripts/Makefile.modfinal
@@ -116,6 +116,15 @@ lineinfo_ldflags_last = $(filter --be8 --build-id --build-id=%,		\
 	rm -f $@.lineinfo_pre $@.lineinfo.o
 endif
 
+ifdef CONFIG_FTRACE_MODULE_HINTS
+ftrace_sorttable := $(objtree)/scripts/sorttable
+$(modules:%.o=%.ko): $(ftrace_sorttable)
+cmd_ld_ko_o += ; $(ftrace_sorttable) -m $@ > $@.hints;		\
+	if test -s $@.hints; then					\
+		$(OBJCOPY) --add-section .ftrace_sites=$@.hints $@;	\
+	fi; rm -f $@.hints
+endif
+
 # Re-generate module BTFs if either module's .ko or vmlinux changed
 %.ko: %.o %.mod.o .module-common.o $(objtree)/scripts/module.lds $(and $(CONFIG_DEBUG_INFO_BTF_MODULES),$(KBUILD_BUILTIN),$(objtree)/vmlinux) $(and $(CONFIG_KALLSYMS_LINEINFO_MODULES),$(objtree)/scripts/gen_lineinfo $(srctree)/scripts/gen-mod-lineinfo.sh) FORCE
 	+$(call if_changed,ld_ko_o)
diff --git a/scripts/sorttable.c b/scripts/sorttable.c
index 88e49a5c4251..dbb86fdc5b36 100644
--- a/scripts/sorttable.c
+++ b/scripts/sorttable.c
@@ -979,6 +979,128 @@ static int do_file(char const *const fname, void *addr)
 	return do_sort(ehdr, fname, custom_sort);
 }
 
+#ifdef MCOUNT_SORT_ENABLED
+/*
+ * For ET_REL, addresses are only comparable within one section. Record
+ * the ordinal of a nearby function in the input symbol table for each
+ * call site. Counting just STT_FUNC makes the hints survive strip -g,
+ * which removes file and section symbols. Zero requests a full lookup.
+ */
+struct mod_func {
+	uint64_t offset;
+	uint32_t section;
+	uint32_t ordinal;
+};
+
+static int cmp_mod_func(const void *a, const void *b)
+{
+	const struct mod_func *x = a, *y = b;
+
+	if (x->section != y->section)
+		return x->section < y->section ? -1 : 1;
+	return (x->offset > y->offset) - (x->offset < y->offset);
+}
+
+static uint32_t mod_func_hint(struct mod_func *funcs, size_t nr,
+			      uint32_t section, uint64_t offset)
+{
+	struct mod_func key = { .section = section, .offset = offset };
+	size_t lo = 0, hi = nr;
+
+	while (lo < hi) {
+		size_t mid = lo + (hi - lo) / 2;
+
+		if (cmp_mod_func(&funcs[mid], &key) <= 0)
+			lo = mid + 1;
+		else
+			hi = mid;
+	}
+
+	/* x86-64 can put ENDBR64 between the symbol and the call. */
+	if (!lo || funcs[lo - 1].section != section ||
+	    offset - funcs[lo - 1].offset > 4)
+		return 0;
+	return funcs[lo - 1].ordinal;
+}
+
+static int module_hints(const char *path)
+{
+	Elf_Shdr *sites = NULL, *relocs = NULL;
+	struct mod_func *funcs = NULL;
+	uint32_t *hints = NULL;
+	size_t i, nr = 0, count;
+	struct elf_file elf;
+	int ret = -1;
+
+	if (elf_open_ro(path, 1 << ET_REL, &elf))
+		return -1;
+	if (elf_map_machine(elf.base) != EM_X86_64 ||
+	    elf_map_long_size(elf.base) != 8)
+		goto out;
+
+	for (i = 1; i < elf.shnum; i++) {
+		Elf_Shdr *sh = elf_section(&elf, i);
+
+		if (!strcmp(elf_section_name(&elf, sh), "__mcount_loc"))
+			sites = sh;
+		if (shdr_type(sh) == SHT_RELA &&
+		    !strcmp(elf_section_name(&elf, sh), ".rela__mcount_loc"))
+			relocs = sh;
+	}
+
+	if (!sites || !relocs) {
+		ret = 0;
+		goto out;
+	}
+
+	count = shdr_size(sites) / sizeof(uint64_t);
+	funcs = calloc(elf.nr_syms, sizeof(*funcs));
+	hints = calloc(count, sizeof(*hints));
+	if (!funcs || !hints)
+		goto out;
+
+	for (i = 1; i < elf.nr_syms; i++) {
+		Elf_Sym *sym = elf_symbol(&elf, i);
+
+		if (sym_type(sym) != STT_FUNC)
+			continue;
+		funcs[nr].section = sym_shndx(sym);
+		funcs[nr].offset = sym_value(sym);
+		funcs[nr].ordinal = nr + 1;
+		nr++;
+	}
+	qsort(funcs, nr, sizeof(*funcs), cmp_mod_func);
+
+	for (i = 0; i < shdr_size(relocs) / sizeof(Elf64_Rela); i++) {
+		Elf_Rela *r = elf.base + shdr_offset(relocs) + i * sizeof(Elf64_Rela);
+		size_t slot = rela_offset(r) / sizeof(uint64_t);
+		size_t index = ELF64_R_SYM(rela_info(r));
+		Elf_Sym *sym;
+		uint32_t hint;
+
+		if (slot >= count || index >= elf.nr_syms)
+			goto out;
+		if (ELF64_R_TYPE(rela_info(r)) != R_X86_64_64)
+			continue;
+		sym = elf_symbol(&elf, index);
+		if (!sym_shndx(sym) || sym_shndx(sym) >= SHN_LORESERVE)
+			continue;
+		hint = mod_func_hint(funcs, nr, sym_shndx(sym),
+				     sym_value(sym) + rela_addend(r));
+		elf_parser.w(hint, &hints[slot]);
+	}
+	if (fwrite(hints, sizeof(*hints), count, stdout) == count && !fflush(stdout))
+		ret = 0;
+out:
+	if (ret)
+		fprintf(stderr, "%s: cannot generate module ftrace hints\n", path);
+	free(funcs);
+	free(hints);
+	elf_close(&elf);
+	return ret;
+}
+#endif
+
 int main(int argc, char *argv[])
 {
 	int i, n_error = 0;  /* gcc-4.3.0 false positive complaint */
@@ -986,6 +1108,10 @@ int main(int argc, char *argv[])
 	void *addr = NULL;
 	int c;
 
+#ifdef MCOUNT_SORT_ENABLED
+	if (argc == 3 && !strcmp(argv[1], "-m"))
+		return !!module_hints(argv[2]);
+#endif
 	while ((c = getopt(argc, argv, "s:")) >= 0) {
 		switch (c) {
 		case 's':

-- 
2.56.0

