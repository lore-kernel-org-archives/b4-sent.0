From: Jim Cromie <jim.cromie@gmail.com>
Date: Sun, 27 Dec 2026 13:23:45 -0700
Subject: [PATCH v2 2/3] dyndbg: move prefix buffer into noinline slow path
 for __dynamic_*_dbg()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-dd-rc0-v2-2-6bb93d685fe7@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798403026; l=7494;
 i=jim.cromie@gmail.com; s=20260203; h=from:subject:message-id;
 bh=hXCGj/5wVbZCn9DzBmY/R9HE2P89GTgX3orGORQUak8=;
 b=5F8MMqHw/RH4StI92xwQjfBWkffnB8YL5A4BF+zl2lvE+7FV6s9bte96LbXdeBo5+YXL3TSfD
 lgt13QAW+snATSp+6eJeUGPd2eBFHwD2h4CsvRoZpDBEnCEdL1ca9u6
X-Developer-Key: i=jim.cromie@gmail.com; a=ed25519;
 pk=C6E5ODlPQo7ZBynATXH9wg7K6HxP0pIXyf4s38Qw0XE=
X-Endpoint-Received: by B4 Relay for jim.cromie@gmail.com/20260203 with auth_id=958
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On x86_64 with CONFIG_INIT_STACK_ALL_ZERO=y, moving char buf[PREFIX_SIZE]
out of the fast path into noinline slow-path helpers cuts stack frame
sizes on every enabled callsite:

  __dynamic_dev_dbg():     264 B -> 112 B (-152 B)
  __dynamic_netdev_dbg():  280 B -> 136 B (-144 B)

(__dynamic_ibdev_dbg() is unmeasured here; CONFIG_INFINIBAND=n in this
build config.  __dynamic_pr_debug() is further reduced in the following
commit.)

Merely dropping the explicit `= ""` initializer while keeping
char buf[PREFIX_SIZE] declared before the _DPRINTK_FLAGS_INCL_ANY check
still triggers -ftrivial-auto-var-init=zero (default under
CONFIG_INIT_STACK_ALL_ZERO=y on GCC 12+ and Clang), emitting the
128-byte stack zero-fill in all four __dynamic_*_dbg() functions.

Add static noinline __dynamic_*_dbg_prefix() helpers for pr_debug,
dev_dbg, netdev_dbg, and ibdev_dbg, keeping the 128-byte prefix buffer
strictly inside those slow paths.  NUL-terminate buf[0] at the start of
__dynamic_emit_prefix(), drop the now-unused dynamic_emit_prefix()
wrapper, and omit the leading empty prefix argument on the fast paths.

Signed-off-by: Jim Cromie <jim.cromie@gmail.com>
---
v2:
- Move char buf[PREFIX_SIZE] into static noinline slow-path helpers for
  all four __dynamic_*_dbg() functions so CONFIG_INIT_STACK_ALL_ZERO=y
  no longer zero-initializes 128 bytes on every fast-path call (Sashiko
  v1 review).
- Drop the now-unused dynamic_emit_prefix() wrapper.
- Add x86_64 stack frame measurements.
---
 lib/dynamic_debug.c | 117 ++++++++++++++++++++++++++++++++++++----------------
 1 file changed, 81 insertions(+), 36 deletions(-)

diff --git a/lib/dynamic_debug.c b/lib/dynamic_debug.c
index 70600b460434..fab25b9ce7be 100644
--- a/lib/dynamic_debug.c
+++ b/lib/dynamic_debug.c
@@ -875,6 +875,8 @@ static char *__dynamic_emit_prefix(const struct _ddebug *desc, char *buf)
 	int pos_after_tid;
 	int pos = 0;
 
+	buf[0] = '\0';
+
 	if (desc->flags & _DPRINTK_FLAGS_INCL_TID) {
 		if (in_interrupt())
 			pos += snprintf(buf + pos, remaining(pos), "<intr> ");
@@ -903,33 +905,52 @@ static char *__dynamic_emit_prefix(const struct _ddebug *desc, char *buf)
 	return buf;
 }
 
-static inline char *dynamic_emit_prefix(struct _ddebug *desc, char *buf)
+static noinline void __dynamic_pr_debug_prefix(struct _ddebug *descriptor,
+					       const char *fmt, va_list *args)
 {
-	if (unlikely(desc->flags & _DPRINTK_FLAGS_INCL_ANY))
-		return __dynamic_emit_prefix(desc, buf);
-	return buf;
+	struct va_format vaf = {
+		.fmt = fmt,
+		.va = args,
+	};
+	char buf[PREFIX_SIZE];
+
+	printk(KERN_DEBUG "%s%pV",
+	       __dynamic_emit_prefix(descriptor, buf), &vaf);
 }
 
 void __dynamic_pr_debug(struct _ddebug *descriptor, const char *fmt, ...)
 {
 	va_list args;
 	struct va_format vaf;
-	char buf[PREFIX_SIZE] = "";
 
 	BUG_ON(!descriptor);
 	BUG_ON(!fmt);
 
 	va_start(args, fmt);
 
-	vaf.fmt = fmt;
-	vaf.va = &args;
-
-	printk(KERN_DEBUG "%s%pV", dynamic_emit_prefix(descriptor, buf), &vaf);
+	if (likely(!(descriptor->flags & _DPRINTK_FLAGS_INCL_ANY))) {
+		vaf.fmt = fmt;
+		vaf.va = &args;
+		printk(KERN_DEBUG "%pV", &vaf);
+	} else {
+		__dynamic_pr_debug_prefix(descriptor, fmt, &args);
+	}
 
 	va_end(args);
 }
 EXPORT_SYMBOL(__dynamic_pr_debug);
 
+static noinline void __dynamic_dev_dbg_prefix(struct _ddebug *descriptor,
+					      const struct device *dev,
+					      struct va_format *vaf)
+{
+	char buf[PREFIX_SIZE];
+
+	dev_printk_emit(LOGLEVEL_DEBUG, dev, "%s%s %s: %pV",
+			__dynamic_emit_prefix(descriptor, buf),
+			dev_driver_string(dev), dev_name(dev), vaf);
+}
+
 void __dynamic_dev_dbg(struct _ddebug *descriptor,
 		      const struct device *dev, const char *fmt, ...)
 {
@@ -944,16 +965,13 @@ void __dynamic_dev_dbg(struct _ddebug *descriptor,
 	vaf.fmt = fmt;
 	vaf.va = &args;
 
-	if (!dev) {
+	if (!dev)
 		printk(KERN_DEBUG "(NULL device *): %pV", &vaf);
-	} else {
-		char buf[PREFIX_SIZE] = "";
-
-		dev_printk_emit(LOGLEVEL_DEBUG, dev, "%s%s %s: %pV",
-				dynamic_emit_prefix(descriptor, buf),
-				dev_driver_string(dev), dev_name(dev),
-				&vaf);
-	}
+	else if (unlikely(descriptor->flags & _DPRINTK_FLAGS_INCL_ANY))
+		__dynamic_dev_dbg_prefix(descriptor, dev, &vaf);
+	else
+		dev_printk_emit(LOGLEVEL_DEBUG, dev, "%s %s: %pV",
+				dev_driver_string(dev), dev_name(dev), &vaf);
 
 	va_end(args);
 }
@@ -961,6 +979,20 @@ EXPORT_SYMBOL(__dynamic_dev_dbg);
 
 #ifdef CONFIG_NET
 
+static noinline void __dynamic_netdev_dbg_prefix(struct _ddebug *descriptor,
+						 const struct net_device *dev,
+						 struct va_format *vaf)
+{
+	char buf[PREFIX_SIZE];
+
+	dev_printk_emit(LOGLEVEL_DEBUG, dev->dev.parent,
+			"%s%s %s %s%s: %pV",
+			__dynamic_emit_prefix(descriptor, buf),
+			dev_driver_string(dev->dev.parent),
+			dev_name(dev->dev.parent),
+			netdev_name(dev), netdev_reg_state(dev), vaf);
+}
+
 void __dynamic_netdev_dbg(struct _ddebug *descriptor,
 			  const struct net_device *dev, const char *fmt, ...)
 {
@@ -976,15 +1008,15 @@ void __dynamic_netdev_dbg(struct _ddebug *descriptor,
 	vaf.va = &args;
 
 	if (dev && dev->dev.parent) {
-		char buf[PREFIX_SIZE] = "";
-
-		dev_printk_emit(LOGLEVEL_DEBUG, dev->dev.parent,
-				"%s%s %s %s%s: %pV",
-				dynamic_emit_prefix(descriptor, buf),
-				dev_driver_string(dev->dev.parent),
-				dev_name(dev->dev.parent),
-				netdev_name(dev), netdev_reg_state(dev),
-				&vaf);
+		if (unlikely(descriptor->flags & _DPRINTK_FLAGS_INCL_ANY))
+			__dynamic_netdev_dbg_prefix(descriptor, dev, &vaf);
+		else
+			dev_printk_emit(LOGLEVEL_DEBUG, dev->dev.parent,
+					"%s %s %s%s: %pV",
+					dev_driver_string(dev->dev.parent),
+					dev_name(dev->dev.parent),
+					netdev_name(dev),
+					netdev_reg_state(dev), &vaf);
 	} else if (dev) {
 		printk(KERN_DEBUG "%s%s: %pV", netdev_name(dev),
 		       netdev_reg_state(dev), &vaf);
@@ -1000,6 +1032,20 @@ EXPORT_SYMBOL(__dynamic_netdev_dbg);
 
 #if IS_ENABLED(CONFIG_INFINIBAND)
 
+static noinline void __dynamic_ibdev_dbg_prefix(struct _ddebug *descriptor,
+						const struct ib_device *ibdev,
+						struct va_format *vaf)
+{
+	char buf[PREFIX_SIZE];
+
+	dev_printk_emit(LOGLEVEL_DEBUG, ibdev->dev.parent,
+			"%s%s %s %s: %pV",
+			__dynamic_emit_prefix(descriptor, buf),
+			dev_driver_string(ibdev->dev.parent),
+			dev_name(ibdev->dev.parent),
+			dev_name(&ibdev->dev), vaf);
+}
+
 void __dynamic_ibdev_dbg(struct _ddebug *descriptor,
 			 const struct ib_device *ibdev, const char *fmt, ...)
 {
@@ -1012,15 +1058,14 @@ void __dynamic_ibdev_dbg(struct _ddebug *descriptor,
 	vaf.va = &args;
 
 	if (ibdev && ibdev->dev.parent) {
-		char buf[PREFIX_SIZE] = "";
-
-		dev_printk_emit(LOGLEVEL_DEBUG, ibdev->dev.parent,
-				"%s%s %s %s: %pV",
-				dynamic_emit_prefix(descriptor, buf),
-				dev_driver_string(ibdev->dev.parent),
-				dev_name(ibdev->dev.parent),
-				dev_name(&ibdev->dev),
-				&vaf);
+		if (unlikely(descriptor->flags & _DPRINTK_FLAGS_INCL_ANY))
+			__dynamic_ibdev_dbg_prefix(descriptor, ibdev, &vaf);
+		else
+			dev_printk_emit(LOGLEVEL_DEBUG, ibdev->dev.parent,
+					"%s %s %s: %pV",
+					dev_driver_string(ibdev->dev.parent),
+					dev_name(ibdev->dev.parent),
+					dev_name(&ibdev->dev), &vaf);
 	} else if (ibdev) {
 		printk(KERN_DEBUG "%s: %pV", dev_name(&ibdev->dev), &vaf);
 	} else {

-- 
2.56.1

