From: Jim Cromie <jim.cromie@gmail.com>
Date: Wed, 23 Dec 2026 15:26:12 -0700
Subject: [PATCH 1/3] dyndbg: avoid passing RO string literal to
 ddebug_exec_queries()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-dd-rc0-v1-1-0d4179c6a38b@gmail.com>
References: <20261223-dd-rc0-v1-0-0d4179c6a38b@gmail.com>
In-Reply-To: <20261223-dd-rc0-v1-0-0d4179c6a38b@gmail.com>
To: Jason Baron <jbaron@akamai.com>, 
 Andrew Morton <akpm@linux-foundation.org>
Cc: linux-kernel@vger.kernel.org, Jim Cromie <jim.cromie@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798064782; l=1415;
 i=jim.cromie@gmail.com; s=20260203; h=from:subject:message-id;
 bh=MxW6+SXppd3a2ZGJg2CbXflUMiJ5myQQJMeeR4UVy8M=;
 b=Ug04QP0jHHZjjYQ+QEZuYW7bB/Y/goDIGtJkKVuNpkPFkaAzk3fKvGM2WLt9i0nqagWyMrMWl
 EvKHkLu9evrAjqSssXtkRZGL3qRCirHyI6NT9CjkP4DvxyyLofzjYGP
X-Developer-Key: i=jim.cromie@gmail.com; a=ed25519;
 pk=C6E5ODlPQo7ZBynATXH9wg7K6HxP0pIXyf4s38Qw0XE=
X-Endpoint-Received: by B4 Relay for jim.cromie@gmail.com/20260203 with auth_id=958
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ddebug_dyndbg_param_cb() passes the RO string literal "+p" to
ddebug_exec_queries(), which takes a mutable char * and NUL-terminates
query delimiters and tokens in place.  While "+p" happens not to be
written today because it contains no ';'/'\n' or key=val tokens, passing
a string literal to a mutating parser API is fragile.

Pass a local mutable char dflt_flags[] = "+p" instead.

Signed-off-by: Jim Cromie <jim.cromie@gmail.com>
---
 lib/dynamic_debug.c | 5 +++--
 1 file changed, 3 insertions(+), 2 deletions(-)

diff --git a/lib/dynamic_debug.c b/lib/dynamic_debug.c
index 49334d1aa4b3..d0c31a05b0b6 100644
--- a/lib/dynamic_debug.c
+++ b/lib/dynamic_debug.c
@@ -1272,8 +1272,9 @@ static int ddebug_add_module(struct _ddebug_info *di, const char *modname)
 
 /* helper for ddebug_dyndbg_(boot|module)_param_cb */
 static int ddebug_dyndbg_param_cb(char *param, char *val,
-				const char *modname, int on_err)
+				  const char *modname, int on_err)
 {
+	char dflt_flags[] = "+p";
 	char *sep;
 
 	sep = strchr(param, '.');
@@ -1286,7 +1287,7 @@ static int ddebug_dyndbg_param_cb(char *param, char *val,
 	if (strcmp(param, "dyndbg"))
 		return on_err; /* determined by caller */
 
-	ddebug_exec_queries((val ? val : "+p"), modname);
+	ddebug_exec_queries((val ? val : dflt_flags), modname);
 
 	return 0; /* query failure shouldn't stop module load */
 }

-- 
2.56.1

