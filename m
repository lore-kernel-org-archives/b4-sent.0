From: Jim Cromie <jim.cromie@gmail.com>
Date: Wed, 23 Dec 2026 15:26:14 -0700
Subject: [PATCH 3/3] dyndbg: bypass %pV and prefix buffer in
 __dynamic_pr_debug() fast path
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-dd-rc0-v1-3-0d4179c6a38b@gmail.com>
References: <20261223-dd-rc0-v1-0-0d4179c6a38b@gmail.com>
In-Reply-To: <20261223-dd-rc0-v1-0-0d4179c6a38b@gmail.com>
To: Jason Baron <jbaron@akamai.com>, 
 Andrew Morton <akpm@linux-foundation.org>
Cc: linux-kernel@vger.kernel.org, Jim Cromie <jim.cromie@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798064782; l=1709;
 i=jim.cromie@gmail.com; s=20260203; h=from:subject:message-id;
 bh=gQLwlyJbd8X2Gb9PVipJZhdDVyzPPnY46uVM96GuB4c=;
 b=n3m4keNg+a4THwUw8q2cITNprezh8svEF0wRLvdBVJ2o4Xe11rteY7/1p+VAyWbx5c4nnxV/f
 lvQvwiD9+7kCbb/wbZMJvHE2A8orDUgmH5ZVR1QrtwtfKGOJQttMTAy
X-Developer-Key: i=jim.cromie@gmail.com; a=ed25519;
 pk=C6E5ODlPQo7ZBynATXH9wg7K6HxP0pIXyf4s38Qw0XE=
X-Endpoint-Received: by B4 Relay for jim.cromie@gmail.com/20260203 with auth_id=958
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Skip the 128-byte stack prefix buffer and nested %pV vsnprintf() when
no prefix flags are enabled on a pr_debug() callsite.

When _DPRINTK_FLAGS_INCL_ANY is clear, call vprintk_emit(0,
LOGLEVEL_DEBUG, NULL, fmt, args) directly, and move the prefix-buffer
and %pV printk() path into a static noinline __dynamic_pr_debug_prefix()
helper so the 128-byte buffer stays off the fast-path stack frame.

Signed-off-by: Jim Cromie <jim.cromie@gmail.com>
---
 lib/dynamic_debug.c | 23 +++++++++++++++++------
 1 file changed, 17 insertions(+), 6 deletions(-)

diff --git a/lib/dynamic_debug.c b/lib/dynamic_debug.c
index 194ba61af252..64b28bcbd3ef 100644
--- a/lib/dynamic_debug.c
+++ b/lib/dynamic_debug.c
@@ -864,21 +864,32 @@ static inline const char *dynamic_emit_prefix(struct _ddebug *desc, char *buf)
 	return "";
 }
 
+static noinline void __dynamic_pr_debug_prefix(struct _ddebug *descriptor,
+					       const char *fmt, va_list *args)
+{
+	struct va_format vaf = {
+		.fmt = fmt,
+		.va = args,
+	};
+	char buf[PREFIX_SIZE];
+
+	printk(KERN_DEBUG "%s%pV",
+	       __dynamic_emit_prefix(descriptor, buf), &vaf);
+}
+
 void __dynamic_pr_debug(struct _ddebug *descriptor, const char *fmt, ...)
 {
 	va_list args;
-	struct va_format vaf;
-	char buf[PREFIX_SIZE];
 
 	BUG_ON(!descriptor);
 	BUG_ON(!fmt);
 
 	va_start(args, fmt);
 
-	vaf.fmt = fmt;
-	vaf.va = &args;
-
-	printk(KERN_DEBUG "%s%pV", dynamic_emit_prefix(descriptor, buf), &vaf);
+	if (likely(!(descriptor->flags & _DPRINTK_FLAGS_INCL_ANY)))
+		vprintk_emit(0, LOGLEVEL_DEBUG, NULL, fmt, args);
+	else
+		__dynamic_pr_debug_prefix(descriptor, fmt, &args);
 
 	va_end(args);
 }

-- 
2.56.1

