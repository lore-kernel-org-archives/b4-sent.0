From: Jim Cromie <jim.cromie@gmail.com>
Date: Wed, 23 Dec 2026 15:26:13 -0700
Subject: [PATCH 2/3] dyndbg: avoid 128-byte stack zero-init on every
 __dynamic_*_dbg()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-dd-rc0-v1-2-0d4179c6a38b@gmail.com>
References: <20261223-dd-rc0-v1-0-0d4179c6a38b@gmail.com>
In-Reply-To: <20261223-dd-rc0-v1-0-0d4179c6a38b@gmail.com>
To: Jason Baron <jbaron@akamai.com>, 
 Andrew Morton <akpm@linux-foundation.org>
Cc: linux-kernel@vger.kernel.org, Jim Cromie <jim.cromie@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798064782; l=2587;
 i=jim.cromie@gmail.com; s=20260203; h=from:subject:message-id;
 bh=x3Vodu4eXkWjiz/wU2ezX1SLZkx/p/3xO2j2CuCdey8=;
 b=kEoURq34pUBIR69lC+vH2ICL7oPv4cMJJXSQu0CKQ1fxkqztbupp0LTaJCAe54zPDxCC55p1u
 U74GilJa8GzAz0u3iwfuAykX0lKm8frZZDeQK8fP9GRou4+WGECNjyX
X-Developer-Key: i=jim.cromie@gmail.com; a=ed25519;
 pk=C6E5ODlPQo7ZBynATXH9wg7K6HxP0pIXyf4s38Qw0XE=
X-Endpoint-Received: by B4 Relay for jim.cromie@gmail.com/20260203 with auth_id=958
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Avoid zero-initializing the 128-byte prefix buffer on every
__dynamic_*_dbg() call when no prefix flags are enabled.

Currently all four __dynamic_*_dbg() helpers declare
char buf[PREFIX_SIZE] = "", forcing a 128-byte memset on the stack on
every enabled callsite even when _DPRINTK_FLAGS_INCL_ANY is 0. Leave
buf uninitialized, return "" directly from dynamic_emit_prefix() when
no prefix flags are set, and NUL-terminate buf[0] at the start of
__dynamic_emit_prefix().

Signed-off-by: Jim Cromie <jim.cromie@gmail.com>
---
 lib/dynamic_debug.c | 14 ++++++++------
 1 file changed, 8 insertions(+), 6 deletions(-)

diff --git a/lib/dynamic_debug.c b/lib/dynamic_debug.c
index d0c31a05b0b6..194ba61af252 100644
--- a/lib/dynamic_debug.c
+++ b/lib/dynamic_debug.c
@@ -827,6 +827,8 @@ static char *__dynamic_emit_prefix(const struct _ddebug *desc, char *buf)
 	int pos_after_tid;
 	int pos = 0;
 
+	buf[0] = '\0';
+
 	if (desc->flags & _DPRINTK_FLAGS_INCL_TID) {
 		if (in_interrupt())
 			pos += snprintf(buf + pos, remaining(pos), "<intr> ");
@@ -855,18 +857,18 @@ static char *__dynamic_emit_prefix(const struct _ddebug *desc, char *buf)
 	return buf;
 }
 
-static inline char *dynamic_emit_prefix(struct _ddebug *desc, char *buf)
+static inline const char *dynamic_emit_prefix(struct _ddebug *desc, char *buf)
 {
 	if (unlikely(desc->flags & _DPRINTK_FLAGS_INCL_ANY))
 		return __dynamic_emit_prefix(desc, buf);
-	return buf;
+	return "";
 }
 
 void __dynamic_pr_debug(struct _ddebug *descriptor, const char *fmt, ...)
 {
 	va_list args;
 	struct va_format vaf;
-	char buf[PREFIX_SIZE] = "";
+	char buf[PREFIX_SIZE];
 
 	BUG_ON(!descriptor);
 	BUG_ON(!fmt);
@@ -899,7 +901,7 @@ void __dynamic_dev_dbg(struct _ddebug *descriptor,
 	if (!dev) {
 		printk(KERN_DEBUG "(NULL device *): %pV", &vaf);
 	} else {
-		char buf[PREFIX_SIZE] = "";
+		char buf[PREFIX_SIZE];
 
 		dev_printk_emit(LOGLEVEL_DEBUG, dev, "%s%s %s: %pV",
 				dynamic_emit_prefix(descriptor, buf),
@@ -928,7 +930,7 @@ void __dynamic_netdev_dbg(struct _ddebug *descriptor,
 	vaf.va = &args;
 
 	if (dev && dev->dev.parent) {
-		char buf[PREFIX_SIZE] = "";
+		char buf[PREFIX_SIZE];
 
 		dev_printk_emit(LOGLEVEL_DEBUG, dev->dev.parent,
 				"%s%s %s %s%s: %pV",
@@ -964,7 +966,7 @@ void __dynamic_ibdev_dbg(struct _ddebug *descriptor,
 	vaf.va = &args;
 
 	if (ibdev && ibdev->dev.parent) {
-		char buf[PREFIX_SIZE] = "";
+		char buf[PREFIX_SIZE];
 
 		dev_printk_emit(LOGLEVEL_DEBUG, ibdev->dev.parent,
 				"%s%s %s %s: %pV",

-- 
2.56.1

