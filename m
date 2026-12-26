From: Jim Cromie <jim.cromie@gmail.com>
Date: Sat, 26 Dec 2026 11:35:16 -0700
Subject: [PATCH v3 2/6] vmlinux.lds.h: refactor BOUNDED_SECTION_* macros
 into bounded_sections.lds.h
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-vmlinux-lds-v3-2-245fba1c80de@gmail.com>
References: <20261226-vmlinux-lds-v3-0-245fba1c80de@gmail.com>
In-Reply-To: <20261226-vmlinux-lds-v3-0-245fba1c80de@gmail.com>
To: Arnd Bergmann <arnd@arndb.de>, Jason Baron <jbaron@akamai.com>, 
 Luis Chamberlain <mcgrof@kernel.org>, Petr Pavlu <petr.pavlu@suse.com>, 
 Daniel Gomez <da.gomez@kernel.org>, Sami Tolvanen <samitolvanen@google.com>, 
 Aaron Tomlin <atomlin@atomlin.com>, 
 Andrew Morton <akpm@linux-foundation.org>
Cc: linux-kernel@vger.kernel.org, linux-arch@vger.kernel.org, 
 linux-modules@vger.kernel.org, Andy Whitcroft <apw@canonical.com>, 
 Joe Perches <joe@perches.com>, Jim Cromie <jim.cromie@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798310136; l=2991;
 i=jim.cromie@gmail.com; s=20260203; h=from:subject:message-id;
 bh=MjGHSetJtZXMR6cHaYwETLHmbPmSm9tA0YYehCNXx5k=;
 b=FLQy4vM0sgX8QoejmZMQVjNrz8irAdJb65VFMBrF9eK/pLtOTibwpwGcMtcCPku0Sw8yndQmi
 bwL7mU6JprRBTmE8j+RScoxSDJwkd5/MY5ECXp+JSFPvXfVP809xmPq
X-Developer-Key: i=jim.cromie@gmail.com; a=ed25519;
 pk=C6E5ODlPQo7ZBynATXH9wg7K6HxP0pIXyf4s38Qw0XE=
X-Endpoint-Received: by B4 Relay for jim.cromie@gmail.com/20260203 with auth_id=958
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Move BOUNDED_SECTION_* macros to a new helper header,
include/asm-generic/bounded_sections.lds.h, and include it back into
vmlinux.lds.h.  This lets dyndbg.lds.h pull in BOUNDED_SECTION_BY()
without including all of vmlinux.lds.h from scripts/module.lds.S.

Cc: Arnd Bergmann <arnd@arndb.de>
Cc: linux-arch@vger.kernel.org
Signed-off-by: Jim Cromie <jim.cromie@gmail.com>
---
v3:
- Align SPDX-License-Identifier to GPL-2.0-only.
- Rename include guard to __ASM_GENERIC_BOUNDED_SECTIONS_LDS_H.
- Clarify split rationale (dyndbg.lds.h reuse without pulling all of
  vmlinux.lds.h into scripts/module.lds.S).

This patch ignores a checkpatch warning, because the new file is
covered by "GENERIC INCLUDE/ASM HEADER FILES" in MAINTAINERS.
---
 include/asm-generic/bounded_sections.lds.h | 20 ++++++++++++++++++++
 include/asm-generic/vmlinux.lds.h          | 16 +---------------
 2 files changed, 21 insertions(+), 15 deletions(-)

diff --git a/include/asm-generic/bounded_sections.lds.h b/include/asm-generic/bounded_sections.lds.h
new file mode 100644
index 000000000000..3c89f914b0f3
--- /dev/null
+++ b/include/asm-generic/bounded_sections.lds.h
@@ -0,0 +1,20 @@
+/* SPDX-License-Identifier: GPL-2.0-only */
+#ifndef __ASM_GENERIC_BOUNDED_SECTIONS_LDS_H
+#define __ASM_GENERIC_BOUNDED_SECTIONS_LDS_H
+
+#define BOUNDED_SECTION_PRE_LABEL(_sec_, _label_, _BEGIN_, _END_)	\
+	_BEGIN_##_label_ = .;						\
+	KEEP(*(_sec_))							\
+	_END_##_label_ = .;
+
+#define BOUNDED_SECTION_POST_LABEL(_sec_, _label_, _BEGIN_, _END_)	\
+	_label_##_BEGIN_ = .;						\
+	KEEP(*(_sec_))							\
+	_label_##_END_ = .;
+
+#define BOUNDED_SECTION_BY(_sec_, _label_)				\
+	BOUNDED_SECTION_PRE_LABEL(_sec_, _label_, __start, __stop)
+
+#define BOUNDED_SECTION(_sec)	 BOUNDED_SECTION_BY(_sec, _sec)
+
+#endif /* __ASM_GENERIC_BOUNDED_SECTIONS_LDS_H */
diff --git a/include/asm-generic/vmlinux.lds.h b/include/asm-generic/vmlinux.lds.h
index 40b465195d56..4b9de2ca01d0 100644
--- a/include/asm-generic/vmlinux.lds.h
+++ b/include/asm-generic/vmlinux.lds.h
@@ -50,6 +50,7 @@
  *               [__nosave_begin, __nosave_end] for the nosave data
  */
 
+#include <asm-generic/bounded_sections.lds.h>
 #include <asm-generic/codetag.lds.h>
 
 #ifndef LOAD_OFFSET
@@ -211,21 +212,6 @@
 # endif
 #endif
 
-#define BOUNDED_SECTION_PRE_LABEL(_sec_, _label_, _BEGIN_, _END_)	\
-	_BEGIN_##_label_ = .;						\
-	KEEP(*(_sec_))							\
-	_END_##_label_ = .;
-
-#define BOUNDED_SECTION_POST_LABEL(_sec_, _label_, _BEGIN_, _END_)	\
-	_label_##_BEGIN_ = .;						\
-	KEEP(*(_sec_))							\
-	_label_##_END_ = .;
-
-#define BOUNDED_SECTION_BY(_sec_, _label_)				\
-	BOUNDED_SECTION_PRE_LABEL(_sec_, _label_, __start, __stop)
-
-#define BOUNDED_SECTION(_sec)	 BOUNDED_SECTION_BY(_sec, _sec)
-
 #ifdef CONFIG_TRACE_BRANCH_PROFILING
 #define LIKELY_PROFILE()						\
 	BOUNDED_SECTION_BY(_ftrace_annotated_branch, _annotated_branch_profile)

-- 
2.56.1

