From: Jim Cromie <jim.cromie@gmail.com>
Date: Sat, 26 Dec 2026 11:35:17 -0700
Subject: [PATCH v3 3/6] vmlinux.lds.h: enforce ALIGN(8) in
 BOUNDED_SECTION_* macros
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-vmlinux-lds-v3-3-245fba1c80de@gmail.com>
References: <20261226-vmlinux-lds-v3-0-245fba1c80de@gmail.com>
In-Reply-To: <20261226-vmlinux-lds-v3-0-245fba1c80de@gmail.com>
To: Arnd Bergmann <arnd@arndb.de>, Jason Baron <jbaron@akamai.com>, 
 Luis Chamberlain <mcgrof@kernel.org>, Petr Pavlu <petr.pavlu@suse.com>, 
 Daniel Gomez <da.gomez@kernel.org>, Sami Tolvanen <samitolvanen@google.com>, 
 Aaron Tomlin <atomlin@atomlin.com>, 
 Andrew Morton <akpm@linux-foundation.org>
Cc: linux-kernel@vger.kernel.org, linux-arch@vger.kernel.org, 
 linux-modules@vger.kernel.org, Andy Whitcroft <apw@canonical.com>, 
 Joe Perches <joe@perches.com>, Jim Cromie <jim.cromie@gmail.com>, 
 Louis Chauvet <louis.chauvet@bootlin.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798310136; l=6890;
 i=jim.cromie@gmail.com; s=20260203; h=from:subject:message-id;
 bh=amjUGz3de5WG02qWFjBlUkuyvP/G1UyJItc/FSLkTjA=;
 b=9qF93y6KxyJk3WAFx2hOQj/BvgZFRyD8AY9ONufNsKEGnDicpUABD+TBWcLRhTQJ4FiFM8EQQ
 vXz9LlyE6f8D5OVbLj+sHci/NCUToynwBKQRPYq8zFfXVCGNKXyGNpb
X-Developer-Key: i=jim.cromie@gmail.com; a=ed25519;
 pk=C6E5ODlPQo7ZBynATXH9wg7K6HxP0pIXyf4s38Qw0XE=
X-Endpoint-Received: by B4 Relay for jim.cromie@gmail.com/20260203 with auth_id=958
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Almost all uses of the BOUNDED_SECTION_* macros expect 8-byte
alignment, either explicitly or by following an 8-byte-aligned section
containing 8-byte-multiple objects.  However, the macros themselves do
not emit `. = ALIGN(8);` before setting the start symbol.

On i386, struct ddebug_class_map is 32 bytes today and explicitly
__aligned(8), so mainline is safe.  In follow-up classmap patches that
shrink struct ddebug_class_map without __aligned(8), __start___dyndbg
inherits the 4-byte-aligned location counter `.` left by
__dyndbg_classes, causing ld to pad between __start___dyndbg and
element 0 and triggering a NULL pointer deref in dynamic_debug_init().

Fix this by emitting `. = ALIGN(_ALIGNED_);` inside
BOUNDED_SECTION_PRE_LABEL_ALIGNED and
BOUNDED_SECTION_POST_LABEL_ALIGNED, defaulting to 8 in the existing
macros.  Add _ALIGNED variants (suggested by Louis Chauvet) for
sections with explicit non-8-byte alignment.

Update BOUNDED_SECTION uses inside explicit `. = ALIGN(x)` stanzas to
use _ALIGNED variants: EXCEPTION_TABLE, BTF, BTF_INLINE,
ORC_UNWIND_TABLE, TRACEDATA, INIT_SETUP, and NOTES.  Keep the outer
ALIGNs so symbols between them are not re-aligned.  (4-byte sections
such as __kcfi_traps are bumped to 8-byte alignment, which is safe as
8 is a multiple of 4.)

At the top of ORC_UNWIND_TABLE, add `. = ALIGN(4);` to match the
__aligned(4) static const u8 orc_header[] added in commit b9f174c811e3
("x86/unwind/orc: Add ELF section with ORC version identifier").

Suggested-by: Louis Chauvet <louis.chauvet@bootlin.com>
Link: https://lore.kernel.org/lkml/177402491426.6181.12855763650074831089.b4-review@b4/
Signed-off-by: Jim Cromie <jim.cromie@gmail.com>
---
v3:
- Convert BTF_INLINE to BOUNDED_SECTION_BY_ALIGNED(..., PAGE_SIZE).
- Wrap INIT_SETUP to <=100 cols; add space before `\` on
  .orc_unwind_ip; tab-align BOUNDED_SECTION(_sec).
- Correct struct ddebug_class_map (32 bytes on i386, latent with
  follow-up classmap patches) and orc_header[] array notes.

Note: ELF notes (Elf32_Nhdr / Elf64_Nhdr) are natively 4-byte aligned;
.BTF_ids does not use BOUNDED_SECTION* since start/end symbols are not
needed.
---
 include/asm-generic/bounded_sections.lds.h | 17 ++++++++++++++---
 include/asm-generic/vmlinux.lds.h          | 21 ++++++++++++---------
 2 files changed, 26 insertions(+), 12 deletions(-)

diff --git a/include/asm-generic/bounded_sections.lds.h b/include/asm-generic/bounded_sections.lds.h
index 3c89f914b0f3..fff1a6ac1959 100644
--- a/include/asm-generic/bounded_sections.lds.h
+++ b/include/asm-generic/bounded_sections.lds.h
@@ -2,19 +2,30 @@
 #ifndef __ASM_GENERIC_BOUNDED_SECTIONS_LDS_H
 #define __ASM_GENERIC_BOUNDED_SECTIONS_LDS_H
 
-#define BOUNDED_SECTION_PRE_LABEL(_sec_, _label_, _BEGIN_, _END_)	\
+#define BOUNDED_SECTION_PRE_LABEL_ALIGNED(_sec_, _label_, _BEGIN_, _END_, _ALIGNED_) \
+	. = ALIGN(_ALIGNED_);						\
 	_BEGIN_##_label_ = .;						\
 	KEEP(*(_sec_))							\
 	_END_##_label_ = .;
 
-#define BOUNDED_SECTION_POST_LABEL(_sec_, _label_, _BEGIN_, _END_)	\
+#define BOUNDED_SECTION_PRE_LABEL(_sec_, _label_, _BEGIN_, _END_)	\
+	BOUNDED_SECTION_PRE_LABEL_ALIGNED(_sec_, _label_, _BEGIN_, _END_, 8)
+
+#define BOUNDED_SECTION_POST_LABEL_ALIGNED(_sec_, _label_, _BEGIN_, _END_, _ALIGNED_) \
+	. = ALIGN(_ALIGNED_);						\
 	_label_##_BEGIN_ = .;						\
 	KEEP(*(_sec_))							\
 	_label_##_END_ = .;
 
+#define BOUNDED_SECTION_POST_LABEL(_sec_, _label_, _BEGIN_, _END_)	\
+	BOUNDED_SECTION_POST_LABEL_ALIGNED(_sec_, _label_, _BEGIN_, _END_, 8)
+
 #define BOUNDED_SECTION_BY(_sec_, _label_)				\
 	BOUNDED_SECTION_PRE_LABEL(_sec_, _label_, __start, __stop)
 
-#define BOUNDED_SECTION(_sec)	 BOUNDED_SECTION_BY(_sec, _sec)
+#define BOUNDED_SECTION_BY_ALIGNED(_sec_, _label_, _ALIGNED_)		\
+	BOUNDED_SECTION_PRE_LABEL_ALIGNED(_sec_, _label_, __start, __stop, _ALIGNED_)
+
+#define BOUNDED_SECTION(_sec)	BOUNDED_SECTION_BY(_sec, _sec)
 
 #endif /* __ASM_GENERIC_BOUNDED_SECTIONS_LDS_H */
diff --git a/include/asm-generic/vmlinux.lds.h b/include/asm-generic/vmlinux.lds.h
index 4b9de2ca01d0..8db449a31b29 100644
--- a/include/asm-generic/vmlinux.lds.h
+++ b/include/asm-generic/vmlinux.lds.h
@@ -644,7 +644,7 @@
 #define EXCEPTION_TABLE(align)						\
 	. = ALIGN(align);						\
 	__ex_table : AT(ADDR(__ex_table) - LOAD_OFFSET) {		\
-		BOUNDED_SECTION_BY(__ex_table, ___ex_table)		\
+		BOUNDED_SECTION_BY_ALIGNED(__ex_table, ___ex_table, align) \
 	}
 
 /*
@@ -654,7 +654,7 @@
 #define BTF_INLINE							\
 	. = ALIGN(PAGE_SIZE);						\
 	.BTF.inline : AT(ADDR(.BTF.inline) - LOAD_OFFSET) {		\
-		BOUNDED_SECTION_BY(.BTF.inline, _BTF_inline)		\
+		BOUNDED_SECTION_BY_ALIGNED(.BTF.inline, _BTF_inline, PAGE_SIZE) \
 	}
 #else
 #define BTF_INLINE
@@ -683,7 +683,7 @@
 #define BTF								\
 	. = ALIGN(PAGE_SIZE);						\
 	.BTF : AT(ADDR(.BTF) - LOAD_OFFSET) {				\
-		BOUNDED_SECTION_BY(.BTF, _BTF)				\
+		BOUNDED_SECTION_BY_ALIGNED(.BTF, _BTF, PAGE_SIZE)	\
 	}								\
 	BTF_INLINE							\
 	BTF_INLINE_LINK						\
@@ -875,16 +875,17 @@
 
 #ifdef CONFIG_UNWINDER_ORC
 #define ORC_UNWIND_TABLE						\
+	. = ALIGN(4);							\
 	.orc_header : AT(ADDR(.orc_header) - LOAD_OFFSET) {		\
-		BOUNDED_SECTION_BY(.orc_header, _orc_header)		\
+		BOUNDED_SECTION_BY_ALIGNED(.orc_header, _orc_header, 4)	\
 	}								\
 	. = ALIGN(4);							\
 	.orc_unwind_ip : AT(ADDR(.orc_unwind_ip) - LOAD_OFFSET) {	\
-		BOUNDED_SECTION_BY(.orc_unwind_ip, _orc_unwind_ip)	\
+		BOUNDED_SECTION_BY_ALIGNED(.orc_unwind_ip, _orc_unwind_ip, 4) \
 	}								\
 	. = ALIGN(2);							\
 	.orc_unwind : AT(ADDR(.orc_unwind) - LOAD_OFFSET) {		\
-		BOUNDED_SECTION_BY(.orc_unwind, _orc_unwind)		\
+		BOUNDED_SECTION_BY_ALIGNED(.orc_unwind, _orc_unwind, 2)	\
 	}								\
 	text_size = _etext - _stext;					\
 	. = ALIGN(4);							\
@@ -912,7 +913,7 @@
 #define TRACEDATA							\
 	. = ALIGN(4);							\
 	.tracedata : AT(ADDR(.tracedata) - LOAD_OFFSET) {		\
-		BOUNDED_SECTION_POST_LABEL(.tracedata, __tracedata, _start, _end) \
+		BOUNDED_SECTION_POST_LABEL_ALIGNED(.tracedata, __tracedata, _start, _end, 4) \
 	}
 #else
 #define TRACEDATA
@@ -941,13 +942,15 @@
 		*(.note.gnu.property)					\
 	}								\
 	.notes : AT(ADDR(.notes) - LOAD_OFFSET) {			\
-		BOUNDED_SECTION_BY(.note.*, _notes)			\
+		/* *(.note.*) are natively 4-byte aligned */		\
+		BOUNDED_SECTION_BY_ALIGNED(.note.*, _notes, 4)		\
 	} NOTES_HEADERS							\
 	NOTES_HEADERS_RESTORE
 
 #define INIT_SETUP(initsetup_align)					\
 		. = ALIGN(initsetup_align);				\
-		BOUNDED_SECTION_POST_LABEL(.init.setup, __setup, _start, _end)
+		BOUNDED_SECTION_POST_LABEL_ALIGNED(.init.setup, __setup,	\
+						   _start, _end, initsetup_align)
 
 #define INIT_CALLS_LEVEL(level)						\
 		__initcall##level##_start = .;				\

-- 
2.56.1

