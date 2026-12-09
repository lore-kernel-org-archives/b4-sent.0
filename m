From: Jim Cromie <jim.cromie@gmail.com>
Date: Tue, 08 Dec 2026 17:47:32 -0700
Subject: [PATCH v4 4/5] dyndbg: Batch static branch updates across queries
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-jump-batch-261128-v4-4-8ed8e73f9dd7@gmail.com>
References: <20261208-jump-batch-261128-v4-0-8ed8e73f9dd7@gmail.com>
In-Reply-To: <20261208-jump-batch-261128-v4-0-8ed8e73f9dd7@gmail.com>
To: Thomas Gleixner <tglx@kernel.org>, Ingo Molnar <mingo@redhat.com>, 
 Borislav Petkov <bp@alien8.de>, Dave Hansen <dave.hansen@linux.intel.com>, 
 x86@kernel.org, "H. Peter Anvin" <hpa@zytor.com>, 
 Peter Zijlstra <peterz@infradead.org>, Josh Poimboeuf <jpoimboe@kernel.org>, 
 Jason Baron <jbaron@akamai.com>, Alice Ryhl <aliceryhl@google.com>, 
 Steven Rostedt <rostedt@goodmis.org>, Ard Biesheuvel <ardb@kernel.org>, 
 Andrew Morton <akpm@linux-foundation.org>
Cc: linux-kernel@vger.kernel.org, Jim Cromie <jim.cromie@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796777259; l=3737;
 i=jim.cromie@gmail.com; s=20260203; h=from:subject:message-id;
 bh=3nDQ8dGv6DiuAB8FPHMmWpoE3ZayR0ivy0+eNK9CmQ4=;
 b=7iohufbqysOjmpnUBFUUMHY9hzL31Ei4VtqMzwnXrB9UIr9s3XeJr9G2k+Wtp3kVthc6OhX98
 Ttycpg8uFrvAqcNz/k0lySE3XaClhIlPaCOGTkGhQRjII8qgid5nJi3
X-Developer-Key: i=jim.cromie@gmail.com; a=ed25519;
 pk=C6E5ODlPQo7ZBynATXH9wg7K6HxP0pIXyf4s38Qw0XE=
X-Endpoint-Received: by B4 Relay for jim.cromie@gmail.com/20260203 with auth_id=958
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Enabling or disabling pr_debug() callsites in ddebug_change() currently
patches each callsite's static branch synchronously, triggering one
cross-CPU text-poke IPI sequence per matched site. Because
ddebug_change() also acquires and releases ddebug_lock on every query,
semicolon-separated multi-queries cannot coalesce updates across
sub-queries either.

Hoist ddebug_lock and wrap the sub-query loop in static_key_batch
inside ddebug_exec_queries(). Disjoint sub-queries (e.g.
"class A +p; class B +p") coalesce into one shared text-poke batch,
while overlapping toggles (e.g. "module foo +p; func bar -p" or
"+p;-p") automatically flush the pending batch when revisiting a key so
the first state settles before queuing the reverse transition.

1. Replace mutex_lock(&ddebug_lock) and mutex_unlock(&ddebug_lock) in
   ddebug_change() with lockdep_assert_held(&ddebug_lock).

2. Acquire ddebug_lock once in ddebug_exec_queries() and wrap the
   sub-query loop in scoped_guard(static_key_batch), flushing all
   queued static branch updates before releasing ddebug_lock.

Signed-off-by: Jim Cromie <jim.cromie@gmail.com>
---
 lib/dynamic_debug.c | 42 +++++++++++++++++++++++-------------------
 1 file changed, 23 insertions(+), 19 deletions(-)

diff --git a/lib/dynamic_debug.c b/lib/dynamic_debug.c
index 18a71a9108d3..1659c0604b18 100644
--- a/lib/dynamic_debug.c
+++ b/lib/dynamic_debug.c
@@ -170,7 +170,7 @@ static struct ddebug_class_map *ddebug_find_valid_class(struct ddebug_table cons
  * Search the tables for _ddebug's which match the given `query' and
  * apply the `flags' and `mask' to them.  Returns number of matching
  * callsites, normally the same as number of changes.  If verbose,
- * logs the changes.  Takes ddebug_lock.
+ * logs the changes.  Caller must hold ddebug_lock.
  */
 static int ddebug_change(const struct ddebug_query *query,
 			 struct flag_settings *modifiers)
@@ -183,8 +183,9 @@ static int ddebug_change(const struct ddebug_query *query,
 	struct ddebug_class_map *map = NULL;
 	int __outvar valid_class;
 
+	lockdep_assert_held(&ddebug_lock);
+
 	/* search for matching ddebugs */
-	mutex_lock(&ddebug_lock);
 	list_for_each_entry(dt, &ddebug_tables, link) {
 
 		/* match against the module name */
@@ -263,7 +264,6 @@ static int ddebug_change(const struct ddebug_query *query,
 			dp->flags = newflags;
 		}
 	}
-	mutex_unlock(&ddebug_lock);
 
 	if (!nfound && verbose)
 		pr_info("no matches for query\n");
@@ -573,26 +573,30 @@ static int ddebug_exec_queries(char *query, const char *modname)
 	char *split;
 	int i, errs = 0, exitcode = 0, rc, nfound = 0;
 
-	for (i = 0; query; query = split) {
-		split = strpbrk(query, ";\n");
-		if (split)
-			*split++ = '\0';
-
-		query = skip_spaces(query);
-		if (!query || !*query || *query == '#')
-			continue;
+	mutex_lock(&ddebug_lock);
+	scoped_guard(static_key_batch) {
+		for (i = 0; query; query = split) {
+			split = strpbrk(query, ";\n");
+			if (split)
+				*split++ = '\0';
+
+			query = skip_spaces(query);
+			if (!query || !*query || *query == '#')
+				continue;
 
-		vpr_info("query %d: \"%s\" mod:%s\n", i, query, modname ?: "*");
+			vpr_info("query %d: \"%s\" mod:%s\n", i, query, modname ?: "*");
 
-		rc = ddebug_exec_query(query, modname);
-		if (rc < 0) {
-			errs++;
-			exitcode = rc;
-		} else {
-			nfound += rc;
+			rc = ddebug_exec_query(query, modname);
+			if (rc < 0) {
+				errs++;
+				exitcode = rc;
+			} else {
+				nfound += rc;
+			}
+			i++;
 		}
-		i++;
 	}
+	mutex_unlock(&ddebug_lock);
 	if (i)
 		v2pr_info("processed %d queries, with %d matches, %d errs\n",
 			 i, nfound, errs);

-- 
2.56.1

