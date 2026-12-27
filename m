From: Jim Cromie <jim.cromie@gmail.com>
Date: Sun, 27 Dec 2026 13:23:44 -0700
Subject: [PATCH v2 1/3] dyndbg: avoid passing RO string literal to
 ddebug_exec_queries()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-dd-rc0-v2-1-6bb93d685fe7@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798403026; l=1417;
 i=jim.cromie@gmail.com; s=20260203; h=from:subject:message-id;
 bh=mCSLAJMsd7N9xHUkktEwsi1lKP21eMfcCfndtuL9Tq0=;
 b=KLVL7Zu7ehWswt7hUxJAmkWykRt6dxNnC8L0DHnj8CLccsXjgXpIc6Cg/9ZTxK7pXuFROXHAo
 khl5za1CvGeD6oLF8F2ghdkyp2/eQ4esgVpT3F7a73D+Xme6oij1kW8
X-Developer-Key: i=jim.cromie@gmail.com; a=ed25519;
 pk=C6E5ODlPQo7ZBynATXH9wg7K6HxP0pIXyf4s38Qw0XE=
X-Endpoint-Received: by B4 Relay for jim.cromie@gmail.com/20260203 with auth_id=958
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ddebug_dyndbg_param_cb() passes the RO string literal "+p" to
ddebug_exec_queries(), which takes a mutable char * and NUL-terminates
query delimiters and tokens in place.  While "+p" happens not to be
written today because it contains no ';', '\n', or key=val tokens,
passing a string literal to a mutating parser API is fragile.

Pass a local mutable char dflt_flags[] = "+p" instead.

Signed-off-by: Jim Cromie <jim.cromie@gmail.com>
---
 lib/dynamic_debug.c | 5 +++--
 1 file changed, 3 insertions(+), 2 deletions(-)

diff --git a/lib/dynamic_debug.c b/lib/dynamic_debug.c
index c13ad55b80a9..70600b460434 100644
--- a/lib/dynamic_debug.c
+++ b/lib/dynamic_debug.c
@@ -1328,8 +1328,9 @@ static int ddebug_add_module(struct _ddebug_info *di, const char *modname)
 
 /* helper for ddebug_dyndbg_(boot|module)_param_cb */
 static int ddebug_dyndbg_param_cb(char *param, char *val,
-				const char *modname, int on_err)
+				  const char *modname, int on_err)
 {
+	char dflt_flags[] = "+p";
 	char *sep;
 
 	sep = strchr(param, '.');
@@ -1342,7 +1343,7 @@ static int ddebug_dyndbg_param_cb(char *param, char *val,
 	if (strcmp(param, "dyndbg"))
 		return on_err; /* determined by caller */
 
-	ddebug_exec_queries((val ? val : "+p"), modname);
+	ddebug_exec_queries((val ? val : dflt_flags), modname);
 
 	return 0; /* query failure shouldn't stop module load */
 }

-- 
2.56.1

