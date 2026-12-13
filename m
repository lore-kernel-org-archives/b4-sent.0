From: Lawrence Lin <deduce@gmail.com>
Date: Sat, 12 Dec 2026 22:35:44 -0600
Subject: [PATCH RFC 1/2] ftrace: Drop weak function entries of modules at
 build time
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-ftrace-mod-weak-buildtime-v1-1-65531f7459df@gmail.com>
References: <20261212-ftrace-mod-weak-buildtime-v1-0-65531f7459df@gmail.com>
In-Reply-To: <20261212-ftrace-mod-weak-buildtime-v1-0-65531f7459df@gmail.com>
To: Steven Rostedt <rostedt@goodmis.org>, 
 Masami Hiramatsu <mhiramat@kernel.org>, Mark Rutland <mark.rutland@arm.com>, 
 Mathieu Desnoyers <mathieu.desnoyers@efficios.com>, 
 Petr Pavlu <petr.pavlu@suse.com>, Nathan Chancellor <nathan@kernel.org>, 
 Nicolas Schier <nsc@kernel.org>
Cc: Luis Chamberlain <mcgrof@kernel.org>, 
 Daniel Gomez <da.gomez@kernel.org>, Sami Tolvanen <samitolvanen@google.com>, 
 Aaron Tomlin <atomlin@atomlin.com>, Stanislaw Gruszka <stf_xl@wp.pl>, 
 David Laight <david.laight.linux@gmail.com>, 
 =?utf-8?q?Krzysztof_Wilczy=C5=84ski?= <kwilczynski@kernel.org>, 
 Yaxiong Tian <tianyaxiong@kylinos.cn>, Tiezhu Yang <yangtiezhu@loongson.cn>, 
 Mitch Hen Chez <mitch9654@gmail.com>, linux-modules@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-trace-kernel@vger.kernel.org, 
 linux-kbuild@vger.kernel.org, Lawrence Lin <deduce@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797136551; l=10234;
 i=deduce@gmail.com; s=default; h=from:subject:message-id;
 bh=KHhdA6/nIbYY9kM0lROGosxZdrJZkO3psN3+1rq+abA=;
 b=YG39H7RkFSrm8xTh/RfjYRqE7XreSKXt49u0bupj9RCIhbhx8ymBW4Tm8xZks+CsKLgk+8Ad8
 4L5Aoia4ItZD7ZfTzCh6AEQGJsdruwAdWIGdAFe1pFQLbInSJ2Y80ao
X-Developer-Key: i=deduce@gmail.com; a=ed25519;
 pk=Ws6hmG/zoco3lMoykbeaYjo9S7a6sDddQY8EALjp9cM=
X-Endpoint-Received: by B4 Relay for deduce@gmail.com/default with auth_id=1106
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A weak function that is overridden inside the module that defines it
loses its symbol when the module is linked, but its code and its
__mcount_loc entry stay. ftrace gets a record for an address that
kallsyms resolves to the function in front of it. Commit b39181f7c690
("ftrace: Add FTRACE_MCOUNT_MAX_OFFSET to avoid adding weak function")
made ftrace_module_enable() check every record of a module for that,
disable the ones it finds and list them as __ftrace_invalid_address___.

For vmlinux, commit ef378c3b8233 ("scripts/sorttable: Zero out weak
functions in mcount_loc table") removes these entries when the kernel is
built. Do the same for modules. Add scripts/mod-weak-mcount and run it on
each module after it is linked. In a module the entries are relocations
against a section, so the tool changes the relocation of every entry that
is in no function symbol to R_*_NONE and zeroes the entry.
ftrace_process_locs() already skips entries that are zero.

This is done for x86_64 only, behind BUILDTIME_MCOUNT_MODULE_WEAK. The
tool reads ELF64 files of the byte order of the host with RELA
relocations, and does not know about entries that are in front of the
function, as on arm64 and riscv.

In an x86_64 build with 52 modules and 49899 __mcount_loc entries, 18
entries are dropped, all in kvm.ko: the weak kvm_arch_*() defaults of
virt/kvm that arch/x86/kvm overrides. available_filter_functions loses
the 18 __ftrace_invalid_address___ lines of kvm and is otherwise the
same. A module built with M= gets the same treatment.

As in vmlinux, the call to __fentry__ in a dropped function is no longer
turned into a nop, because there is no record for it. Nothing can reach
that code.

Assisted-by: Claude:claude-fable-5-2
Signed-off-by: Lawrence Lin <deduce@gmail.com>
---
 kernel/trace/Kconfig      |   9 +++
 scripts/.gitignore        |   1 +
 scripts/Makefile          |   1 +
 scripts/Makefile.modfinal |   7 +-
 scripts/mod-weak-mcount.c | 196 ++++++++++++++++++++++++++++++++++++++++++++++
 5 files changed, 213 insertions(+), 1 deletion(-)

diff --git a/kernel/trace/Kconfig b/kernel/trace/Kconfig
index 35d043b19332..cea1cb4c2309 100644
--- a/kernel/trace/Kconfig
+++ b/kernel/trace/Kconfig
@@ -134,6 +134,15 @@ config BUILDTIME_MCOUNT_SORT
        help
          Sort the mcount_loc section at build time.
 
+config BUILDTIME_MCOUNT_MODULE_WEAK
+       bool
+       default y
+       depends on DYNAMIC_FTRACE && MODULES && X86_64
+       help
+         Drop the mcount_loc entries of weak functions that were
+         overridden from a module when it is linked, as is done for
+         vmlinux.
+
 config TRACER_MAX_TRACE
 	bool
 	select TRACER_SNAPSHOT
diff --git a/scripts/.gitignore b/scripts/.gitignore
index 700456543910..c5168f1dcf24 100644
--- a/scripts/.gitignore
+++ b/scripts/.gitignore
@@ -5,6 +5,7 @@
 /generate_rust_target
 /insert-sys-cert
 /kallsyms
+/mod-weak-mcount
 /module.lds
 /recordmcount
 /rustdoc_test_builder
diff --git a/scripts/Makefile b/scripts/Makefile
index d7fbb7ca098b..b8370c8cfefe 100644
--- a/scripts/Makefile
+++ b/scripts/Makefile
@@ -6,6 +6,7 @@
 hostprogs-always-y				+= kallsyms
 hostprogs-always-$(BUILD_C_RECORDMCOUNT)		+= recordmcount
 hostprogs-always-$(CONFIG_BUILDTIME_TABLE_SORT)		+= sorttable
+hostprogs-always-$(CONFIG_BUILDTIME_MCOUNT_MODULE_WEAK)	+= mod-weak-mcount
 hostprogs-always-$(CONFIG_ASN1)				+= asn1_compiler
 hostprogs-always-$(CONFIG_MODULE_SIG_FORMAT)		+= sign-file
 hostprogs-always-$(CONFIG_SYSTEM_EXTRA_CERTIFICATE)	+= insert-sys-cert
diff --git a/scripts/Makefile.modfinal b/scripts/Makefile.modfinal
index 01a37ec872b9..732b63a8b4dc 100644
--- a/scripts/Makefile.modfinal
+++ b/scripts/Makefile.modfinal
@@ -32,11 +32,16 @@ ifneq ($(WARN_ON_UNUSED_TRACEPOINTS),)
 cmd_check_tracepoint = $(objtree)/scripts/tracepoint-update --module $<;
 endif
 
+ifdef CONFIG_BUILDTIME_MCOUNT_MODULE_WEAK
+cmd_weak_mcount = ; $(objtree)/scripts/mod-weak-mcount $@
+endif
+
 quiet_cmd_ld_ko_o = LD [M]  $@
       cmd_ld_ko_o =							\
 	$(LD) -r $(KBUILD_LDFLAGS)					\
 		$(KBUILD_LDFLAGS_MODULE) $(LDFLAGS_MODULE)		\
-		-T $(objtree)/scripts/module.lds -o $@ $(filter %.o, $^)
+		-T $(objtree)/scripts/module.lds -o $@ $(filter %.o, $^)	\
+	$(cmd_weak_mcount)
 
 quiet_cmd_btf_ko = BTF [M] $@
       cmd_btf_ko = 							\
diff --git a/scripts/mod-weak-mcount.c b/scripts/mod-weak-mcount.c
new file mode 100644
index 000000000000..196eb799184c
--- /dev/null
+++ b/scripts/mod-weak-mcount.c
@@ -0,0 +1,196 @@
+// SPDX-License-Identifier: GPL-2.0-only
+/*
+ * mod-weak-mcount: drop the __mcount_loc entries of a module that are not
+ * inside a function symbol, as sorttable does for vmlinux.
+ *
+ * A weak function that is overridden inside its own module loses its symbol
+ * when the module is linked, but its code and its __mcount_loc entry stay.
+ * Turn the relocation of each such entry into R_*_NONE, so that the entry is
+ * still zero after the module loader has applied the relocations.
+ * ftrace_process_locs() skips zero entries.
+ *
+ * Only ELF64 files of the byte order of the host with RELA relocations.
+ *
+ * Usage: mod-weak-mcount [-n] [-v] module.ko
+ *   -n  change nothing
+ *   -v  print the entries that are dropped
+ */
+#include <elf.h>
+#include <fcntl.h>
+#include <stdint.h>
+#include <stdio.h>
+#include <stdlib.h>
+#include <string.h>
+#include <sys/mman.h>
+#include <sys/stat.h>
+#include <unistd.h>
+
+struct func {
+	uint32_t shndx;
+	uint64_t start;
+	uint64_t end;	/* highest end so far in the section, once sorted */
+};
+
+static int cmp_func(const void *A, const void *B)
+{
+	const struct func *a = A, *b = B;
+
+	if (a->shndx != b->shndx)
+		return a->shndx < b->shndx ? -1 : 1;
+	if (a->start != b->start)
+		return a->start < b->start ? -1 : 1;
+	return 0;
+}
+
+/* Is offset @off of section @shndx inside a function? */
+static int in_func(const struct func *f, size_t nr, uint32_t shndx, uint64_t off)
+{
+	size_t lo = 0, hi = nr;
+
+	/* The first function that starts after @off. */
+	while (lo < hi) {
+		size_t mid = lo + (hi - lo) / 2;
+
+		if (f[mid].shndx < shndx ||
+		    (f[mid].shndx == shndx && f[mid].start <= off))
+			lo = mid + 1;
+		else
+			hi = mid;
+	}
+	if (!lo || f[lo - 1].shndx != shndx)
+		return 0;
+	return off < f[lo - 1].end;
+}
+
+static int host_data(void)
+{
+	const uint16_t one = 1;
+
+	return *(const uint8_t *)&one ? ELFDATA2LSB : ELFDATA2MSB;
+}
+
+int main(int argc, char **argv)
+{
+	Elf64_Shdr *sh, *symsec = NULL, *relasec = NULL;
+	size_t nsym, nrela, nfunc = 0, i, dropped = 0;
+	int verbose = 0, dry_run = 0, opt, fd;
+	unsigned int mcount = 0;
+	struct func *funcs;
+	const char *shstr;
+	const char *path;
+	Elf64_Rela *rela;
+	Elf64_Ehdr *eh;
+	Elf64_Sym *sym;
+	struct stat st;
+	void *map;
+
+	while ((opt = getopt(argc, argv, "nv")) != -1) {
+		if (opt == 'n')
+			dry_run = 1;
+		else if (opt == 'v')
+			verbose = 1;
+		else
+			return 2;
+	}
+	if (optind + 1 != argc) {
+		fprintf(stderr, "usage: mod-weak-mcount [-n] [-v] module.ko\n");
+		return 2;
+	}
+	path = argv[optind];
+
+	fd = open(path, dry_run ? O_RDONLY : O_RDWR);
+	if (fd < 0 || fstat(fd, &st) < 0) {
+		perror(path);
+		return 1;
+	}
+	map = mmap(NULL, st.st_size, PROT_READ | (dry_run ? 0 : PROT_WRITE),
+		   MAP_SHARED, fd, 0);
+	if (map == MAP_FAILED) {
+		perror(path);
+		return 1;
+	}
+	eh = map;
+	if ((size_t)st.st_size < sizeof(*eh) ||
+	    memcmp(eh->e_ident, ELFMAG, SELFMAG) ||
+	    eh->e_ident[EI_CLASS] != ELFCLASS64 ||
+	    eh->e_ident[EI_DATA] != host_data() || eh->e_type != ET_REL) {
+		fprintf(stderr, "%s: not an ELF64 relocatable file in host byte order\n",
+			path);
+		return 1;
+	}
+	sh = map + eh->e_shoff;
+	shstr = map + sh[eh->e_shstrndx].sh_offset;
+
+	for (i = 1; i < eh->e_shnum; i++) {
+		if (sh[i].sh_type == SHT_SYMTAB)
+			symsec = &sh[i];
+		else if (sh[i].sh_type == SHT_PROGBITS &&
+			 !strcmp(shstr + sh[i].sh_name, "__mcount_loc"))
+			mcount = i;
+	}
+	if (!mcount || !symsec)
+		return 0;
+	for (i = 1; i < eh->e_shnum; i++)
+		if (sh[i].sh_type == SHT_RELA && sh[i].sh_info == mcount)
+			relasec = &sh[i];
+	if (!relasec)
+		return 0;
+
+	sym = map + symsec->sh_offset;
+	nsym = symsec->sh_size / sizeof(*sym);
+	rela = map + relasec->sh_offset;
+	nrela = relasec->sh_size / sizeof(*rela);
+
+	funcs = malloc((nsym + 1) * sizeof(*funcs));
+	if (!funcs) {
+		perror("malloc");
+		return 1;
+	}
+	for (i = 1; i < nsym; i++) {
+		if (ELF64_ST_TYPE(sym[i].st_info) != STT_FUNC || !sym[i].st_size ||
+		    sym[i].st_shndx == SHN_UNDEF || sym[i].st_shndx >= SHN_LORESERVE)
+			continue;
+		funcs[nfunc].shndx = sym[i].st_shndx;
+		funcs[nfunc].start = sym[i].st_value;
+		funcs[nfunc].end = sym[i].st_value + sym[i].st_size;
+		nfunc++;
+	}
+	qsort(funcs, nfunc, sizeof(*funcs), cmp_func);
+	for (i = 1; i < nfunc; i++)
+		if (funcs[i].shndx == funcs[i - 1].shndx &&
+		    funcs[i].end < funcs[i - 1].end)
+			funcs[i].end = funcs[i - 1].end;
+
+	for (i = 0; i < nrela; i++) {
+		Elf64_Sym *s = &sym[ELF64_R_SYM(rela[i].r_info)];
+		uint64_t off = s->st_value + rela[i].r_addend;
+
+		/* Already dropped by an earlier run. */
+		if (!ELF64_R_TYPE(rela[i].r_info))
+			continue;
+		if (s->st_shndx == SHN_UNDEF || s->st_shndx >= SHN_LORESERVE)
+			continue;
+		if (in_func(funcs, nfunc, s->st_shndx, off))
+			continue;
+		if (verbose)
+			fprintf(stderr, "%s: drop %s+0x%llx\n", path,
+				shstr + sh[s->st_shndx].sh_name,
+				(unsigned long long)off);
+		dropped++;
+		if (dry_run)
+			continue;
+		/* R_*_NONE is 0 on every architecture. */
+		rela[i].r_info = 0;
+		rela[i].r_addend = 0;
+		if (rela[i].r_offset + 8 <= sh[mcount].sh_size)
+			memset(map + sh[mcount].sh_offset + rela[i].r_offset, 0, 8);
+	}
+	if (verbose)
+		fprintf(stderr, "%s: %zu entries, %zu functions, %zu dropped\n",
+			path, nrela, nfunc, dropped);
+	if (munmap(map, st.st_size) || close(fd)) {
+		perror(path);
+		return 1;
+	}
+	return 0;
+}

-- 
2.56.0

