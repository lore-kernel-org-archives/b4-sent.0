From: Lawrence Lin <deduce@gmail.com>
Date: Sat, 12 Dec 2026 22:35:45 -0600
Subject: [PATCH RFC 2/2] ftrace: Skip the weak function check when enabling
 a module
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-ftrace-mod-weak-buildtime-v1-2-65531f7459df@gmail.com>
References: <20261212-ftrace-mod-weak-buildtime-v1-0-65531f7459df@gmail.com>
In-Reply-To: <20261212-ftrace-mod-weak-buildtime-v1-0-65531f7459df@gmail.com>
To: Steven Rostedt <rostedt@goodmis.org>, 
 Masami Hiramatsu <mhiramat@kernel.org>, Mark Rutland <mark.rutland@arm.com>, 
 Mathieu Desnoyers <mathieu.desnoyers@efficios.com>, 
 Petr Pavlu <petr.pavlu@suse.com>, Nathan Chancellor <nathan@kernel.org>, 
 Nicolas Schier <nsc@kernel.org>
Cc: Luis Chamberlain <mcgrof@kernel.org>, 
 Daniel Gomez <da.gomez@kernel.org>, Sami Tolvanen <samitolvanen@google.com>, 
 Aaron Tomlin <atomlin@atomlin.com>, Stanislaw Gruszka <stf_xl@wp.pl>, 
 David Laight <david.laight.linux@gmail.com>, 
 =?utf-8?q?Krzysztof_Wilczy=C5=84ski?= <kwilczynski@kernel.org>, 
 Yaxiong Tian <tianyaxiong@kylinos.cn>, Tiezhu Yang <yangtiezhu@loongson.cn>, 
 Mitch Hen Chez <mitch9654@gmail.com>, linux-modules@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-trace-kernel@vger.kernel.org, 
 linux-kbuild@vger.kernel.org, Lawrence Lin <deduce@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797136551; l=2032;
 i=deduce@gmail.com; s=default; h=from:subject:message-id;
 bh=vY87vqN/v7paEgOVgy/exfQqva5X7LmMhcriVmJch+g=;
 b=PSIY8FeLPE5GP33U9IzZrUnpBQSiGIb7yeVBjT71w71tAXnFKUM/iZjKU7HpymnDhCsYTw7IG
 nTeLJV5NNmdDUquM+doMqcXod4St6/PBrRmMTY6kA2m7Lf+0lVyqHZO
X-Developer-Key: i=deduce@gmail.com; a=ed25519;
 pk=Ws6hmG/zoco3lMoykbeaYjo9S7a6sDddQY8EALjp9cM=
X-Endpoint-Received: by B4 Relay for deduce@gmail.com/default with auth_id=1106
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

With BUILDTIME_MCOUNT_MODULE_WEAK the entries of overridden weak
functions are gone before a module is loaded, so ftrace_module_enable()
has none to find. Skip the check of each record, and the sorted copy of
the symbol addresses that is made for it.

Time in ftrace_module_enable() in a virtme-ng guest on a Ryzen 7 8745HS,
median of 10 loads:

            before      after
  amdgpu    11.07 ms    0.06 ms
  xfs        4.58 ms    0.02 ms
  i915       3.82 ms    0.02 ms
  kvm        1.44 ms    0.01 ms

Not for merging as it is: the check also catches the records of a module
whose local symbols were removed with "strip --strip-unneeded". Those are
no longer disabled, and reading available_filter_functions then hits the
WARN_ON_ONCE() in t_show() for the first of them.

Assisted-by: Claude:claude-fable-5-2
Signed-off-by: Lawrence Lin <deduce@gmail.com>
---
 kernel/trace/ftrace.c | 6 ++++--
 1 file changed, 4 insertions(+), 2 deletions(-)

diff --git a/kernel/trace/ftrace.c b/kernel/trace/ftrace.c
index 958dd7c9bc8c..21aebc20d4ed 100644
--- a/kernel/trace/ftrace.c
+++ b/kernel/trace/ftrace.c
@@ -8157,8 +8157,10 @@ static inline bool ftrace_mod_rec_is_valid(struct module *mod,
 
 void ftrace_module_enable(struct module *mod)
 {
+	/* Were the weak functions already dropped when the module was linked? */
+	bool check = !IS_ENABLED(CONFIG_BUILDTIME_MCOUNT_MODULE_WEAK);
 	struct ftrace_mod_syms *syms __free(kvfree) =
-		ftrace_disabled ? NULL : ftrace_mod_syms_alloc(mod);
+		ftrace_disabled || !check ? NULL : ftrace_mod_syms_alloc(mod);
 	struct dyn_ftrace *rec;
 	struct ftrace_page *pg;
 
@@ -8197,7 +8199,7 @@ void ftrace_module_enable(struct module *mod)
 		cond_resched();
 
 		/* Weak functions should still be ignored */
-		if (!ftrace_mod_rec_is_valid(mod, syms, rec)) {
+		if (check && !ftrace_mod_rec_is_valid(mod, syms, rec)) {
 			/* Clear all other flags. Should not be enabled anyway */
 			rec->flags = FTRACE_FL_DISABLED;
 			continue;

-- 
2.56.0

