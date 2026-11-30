From: Binoy Ravindran <binoy@vt.edu>
Date: Mon, 30 Nov 2026 18:50:37 -0500
Subject: [PATCH v2 1/2] objtool/klp: Copy constant pool entries for local
 labels
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261130-objtool-klp-cst-v2-1-2718c17fca37@vt.edu>
References: <20261130-objtool-klp-cst-v2-0-2718c17fca37@vt.edu>
In-Reply-To: <20261130-objtool-klp-cst-v2-0-2718c17fca37@vt.edu>
To: Josh Poimboeuf <jpoimboe@kernel.org>, 
 Peter Zijlstra <peterz@infradead.org>, Song Liu <song@kernel.org>, 
 Nathan Chancellor <nathan@kernel.org>, 
 Nick Desaulniers <ndesaulniers@google.com>, 
 Bill Wendling <morbo@google.com>, Justin Stitt <justinstitt@google.com>
Cc: Joe Lawrence <joe.lawrence@redhat.com>, linux-kernel@vger.kernel.org, 
 llvm@lists.linux.dev, Binoy Ravindran <binoy@vt.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796082649; l=3269;
 i=binoy@vt.edu; s=20261123; h=from:subject:message-id;
 bh=NXJkMKiLXytuM16Obruonf8Dl79wkV58pGqZ0Gv4FP8=;
 b=PwXTQBOFhRvhZrd+OSWPLdfS2jbNC5KYQlAkzDdAEo1ppiXMV6gJclbILstJvWd98uHt2O+Yx
 e74nyDbM37oCpkryNGxzKE0WxALsq2vL/N/RQbSLDJpYcG+U3ZHZwdi
X-Developer-Key: i=binoy@vt.edu; a=ed25519;
 pk=4cNdKPHP0InmhK/9bb7Tm2ZMUXUvLGfw1pmVt5b98fA=
X-Endpoint-Received: by B4 Relay for binoy@vt.edu/20261123 with auth_id=1622
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The compiler refers to a constant in a .rodata.cst* pool through a local
label such as .LC32. The label has no size. Since commit 51e1dfce24c8
("objtool/klp: Don't correlate .rodata.cst* constant pool objects"),
klp-diff clones such a label together with its data. But
__clone_symbol() copies data only for a symbol with a nonzero length or
for a section symbol. For a .LC label it copies nothing and places the
label at the current end of the output section.

The patched function then reads whatever ends up at that place when the
module is linked. Building livepatches with klp-build for recent fixes
on v7.4-rc2 (x86-64, GCC 12), three of 54 modules read the wrong 2-byte
constant:

  fib_table_insert()          .LC32  expected 0x0000, reads 0x6e00
  ieee80211_rx_mgmt_beacon()  .LC68  expected 0x0000, reads 0x6e00
  cfg80211_inform_bss_data()  .LC9   expected 0x1000, reads 0x0000

In each case the bytes come from the end of an unrelated string in the
module's .rodata. The modules load and patch without any warning. We
confirmed this in a running kernel: with the first module loaded, the
patched fib_table_insert() loads 0x6e00.

A label in a SHF_MERGE constant pool names one entry of sh_entsize
bytes. Copy that entry when the label has no size. With this change, all
three modules hold the compiler's constants.

Fixes: 51e1dfce24c8 ("objtool/klp: Don't correlate .rodata.cst* constant pool objects")
Assisted-by: Claude:claude-opus-5-5
Acked-by: Joe Lawrence <joe.lawrence@redhat.com>
Signed-off-by: Binoy Ravindran <binoy@vt.edu>
---
 tools/objtool/klp-diff.c | 15 +++++++++++++--
 1 file changed, 13 insertions(+), 2 deletions(-)

diff --git a/tools/objtool/klp-diff.c b/tools/objtool/klp-diff.c
index 95d0d86666d7..f8a638b29a26 100644
--- a/tools/objtool/klp-diff.c
+++ b/tools/objtool/klp-diff.c
@@ -923,6 +923,7 @@ static struct symbol *__clone_symbol(struct elf *elf, struct symbol *patched_sym
 
 	if (data_too && !is_undef_sym(patched_sym)) {
 		struct section *patched_sec = patched_sym->sec;
+		size_t len = patched_sym->len;
 
 		out_sec = find_section_by_name(elf, patched_sec->name);
 		if (!out_sec) {
@@ -946,7 +947,17 @@ static struct symbol *__clone_symbol(struct elf *elf, struct symbol *patched_sym
 		if (!is_sec_sym(patched_sym))
 			offset = ALIGN(sec_size(out_sec), out_sec->sh.sh_addralign);
 
-		if (patched_sym->len || is_sec_sym(patched_sym)) {
+		/*
+		 * A local label in a constant pool (.rodata.cst*) has no size,
+		 * but it names one entry of sh_entsize bytes.  Copy that entry,
+		 * or the label ends up pointing at whatever data follows it.
+		 */
+		if (!len && !is_sec_sym(patched_sym) &&
+		    (patched_sec->sh.sh_flags & SHF_MERGE) &&
+		    !is_string_sec(patched_sec) && patched_sec->sh.sh_entsize)
+			len = patched_sec->sh.sh_entsize;
+
+		if (len || is_sec_sym(patched_sym)) {
 			void *data = NULL;
 			size_t size;
 
@@ -957,7 +968,7 @@ static struct symbol *__clone_symbol(struct elf *elf, struct symbol *patched_sym
 			if (is_sec_sym(patched_sym))
 				size = sec_size(patched_sym->sec);
 			else
-				size = patched_sym->len;
+				size = len;
 
 			if (!elf_add_data(elf, out_sec, data, size))
 				return NULL;

-- 
2.39.5

