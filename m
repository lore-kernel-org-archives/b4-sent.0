From: Jim Cromie <jim.cromie@gmail.com>
Date: Sun, 27 Dec 2026 13:23:46 -0700
Subject: [PATCH v2 3/3] dyndbg: bypass %pV in __dynamic_pr_debug() fast
 path
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-dd-rc0-v2-3-6bb93d685fe7@gmail.com>
References: <20261227-dd-rc0-v2-0-6bb93d685fe7@gmail.com>
In-Reply-To: <20261227-dd-rc0-v2-0-6bb93d685fe7@gmail.com>
To: Jason Baron <jbaron@akamai.com>, 
 Andrew Morton <akpm@linux-foundation.org>, 
 Nathan Chancellor <nathan@kernel.org>, 
 Nick Desaulniers <ndesaulniers@google.com>, 
 Bill Wendling <morbo@google.com>, Justin Stitt <justinstitt@google.com>
Cc: Petr Mladek <pmladek@suse.com>, John Ogness <john.ogness@linutronix.de>, 
 Steven Rostedt <rostedt@goodmis.org>, 
 Sergey Senozhatsky <senozhatsky@chromium.org>, 
 Jason Wessel <jason.wessel@windriver.com>, 
 Daniel Thompson <danielt@kernel.org>, 
 Douglas Anderson <dianders@chromium.org>, printk@lists.linux.dev, 
 kgdb-bugreport@lists.sourceforge.net, linux-kernel@vger.kernel.org, 
 llvm@lists.linux.dev, Jim Cromie <jim.cromie@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798403026; l=2455;
 i=jim.cromie@gmail.com; s=20260203; h=from:subject:message-id;
 bh=bUiUDml+lWepQWO4vgPRQMqgiK/b5/PCt0LCfkyPz+4=;
 b=a+RFH7qwgXbDv1mTSyUVx2z9SdWGxSwS8XRXwK34Q5X4Q+Z6AulFWEgIb80kpqsE+2SLHE9xI
 Q7aeApCY2fMCjrgTgRIq4IA2aIhvSf7rYCDJZmEZ3XjSg3uaw1itsay
X-Developer-Key: i=jim.cromie@gmail.com; a=ed25519;
 pk=C6E5ODlPQo7ZBynATXH9wg7K6HxP0pIXyf4s38Qw0XE=
X-Endpoint-Received: by B4 Relay for jim.cromie@gmail.com/20260203 with auth_id=958
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On x86_64 with CONFIG_INIT_STACK_ALL_ZERO=y, dropping struct va_format
from the __dynamic_pr_debug() fast path cuts its stack frame from 96 B
to 80 B (-16 B) and skips the nested %pV vsnprintf() pass.

When _DPRINTK_FLAGS_INCL_ANY is clear, call
vprintk_emit(0, LOGLEVEL_DEBUG, NULL, fmt, args) directly instead of
formatting through printk(KERN_DEBUG "%pV", &vaf).

Under CONFIG_KGDB_KDB, guard the direct vprintk_emit() call with
kdb_trap_printk && kdb_printf_cpu < 0 (matching vprintk() in
kernel/printk/printk_safe.c) so unprefixed pr_debug() calls still route
through printk() -> vkdb_printf() instead of bypassing kdb capture or
risking a console lock deadlock while secondary CPUs are stopped.

Signed-off-by: Jim Cromie <jim.cromie@gmail.com>
---
v2:
- Add CONFIG_KGDB_KDB guard matching vprintk() so unprefixed pr_debug()
  calls do not bypass kdb printk trapping (Sashiko v1 review).
- Build on the preceding commit which already moved buf[PREFIX_SIZE] into
  __dynamic_pr_debug_prefix().
---
 lib/dynamic_debug.c | 22 +++++++++++++++-------
 1 file changed, 15 insertions(+), 7 deletions(-)

diff --git a/lib/dynamic_debug.c b/lib/dynamic_debug.c
index fab25b9ce7be..549814a6fef5 100644
--- a/lib/dynamic_debug.c
+++ b/lib/dynamic_debug.c
@@ -36,6 +36,7 @@
 #include <linux/sched.h>
 #include <linux/device.h>
 #include <linux/netdevice.h>
+#include <linux/kdb.h>
 
 #include <rdma/ib_verbs.h>
 
@@ -918,23 +919,30 @@ static noinline void __dynamic_pr_debug_prefix(struct _ddebug *descriptor,
 	       __dynamic_emit_prefix(descriptor, buf), &vaf);
 }
 
+static inline bool dyndbg_kdb_trapping(void)
+{
+#ifdef CONFIG_KGDB_KDB
+	/* Keep kdb printk trapping intact via printk() -> vprintk(). */
+	return unlikely(kdb_trap_printk && kdb_printf_cpu < 0);
+#else
+	return false;
+#endif
+}
+
 void __dynamic_pr_debug(struct _ddebug *descriptor, const char *fmt, ...)
 {
 	va_list args;
-	struct va_format vaf;
 
 	BUG_ON(!descriptor);
 	BUG_ON(!fmt);
 
 	va_start(args, fmt);
 
-	if (likely(!(descriptor->flags & _DPRINTK_FLAGS_INCL_ANY))) {
-		vaf.fmt = fmt;
-		vaf.va = &args;
-		printk(KERN_DEBUG "%pV", &vaf);
-	} else {
+	if (likely(!(descriptor->flags & _DPRINTK_FLAGS_INCL_ANY)) &&
+	    !dyndbg_kdb_trapping())
+		vprintk_emit(0, LOGLEVEL_DEBUG, NULL, fmt, args);
+	else
 		__dynamic_pr_debug_prefix(descriptor, fmt, &args);
-	}
 
 	va_end(args);
 }

-- 
2.56.1

