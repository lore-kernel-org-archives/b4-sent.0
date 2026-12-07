From: Lawrence Lin <deduce@gmail.com>
Date: Mon, 07 Dec 2026 01:51:35 -0600
Subject: [PATCH RFC 1/2] kprobes: skip suffix blacklist lookup when module
 has no blacklist
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-kprobes-mod-kallsyms-poc-v1-1-0964708222f3@gmail.com>
References: <20261207-kprobes-mod-kallsyms-poc-v1-0-0964708222f3@gmail.com>
In-Reply-To: <20261207-kprobes-mod-kallsyms-poc-v1-0-0964708222f3@gmail.com>
To: Naveen N Rao <naveen@kernel.org>, 
 "David S. Miller" <davem@davemloft.net>, 
 Masami Hiramatsu <mhiramat@kernel.org>, 
 Luis Chamberlain <mcgrof@kernel.org>, Petr Pavlu <petr.pavlu@suse.com>, 
 Daniel Gomez <da.gomez@kernel.org>, Sami Tolvanen <samitolvanen@google.com>, 
 Aaron Tomlin <atomlin@atomlin.com>
Cc: linux-kernel@vger.kernel.org, linux-trace-kernel@vger.kernel.org, 
 linux-modules@vger.kernel.org, Lawrence Lin <deduce@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796629894; l=1381;
 i=deduce@gmail.com; s=default; h=from:subject:message-id;
 bh=MCgaLh9nYWIXh9OHv7DJWPGE15z5rFEXSUg0RGU6h0A=;
 b=/aTmAronk6BSprtk3S81r/4vtlWbW4rfbTOsN8hePosfJ7wpZGD0jkWl/AJ99J93IU3cUxhEl
 tZivBNbaKRMCk2wPol8jB1YEDWqFU0kfxxhkpfVMRFOpbrs224AK4DT
X-Developer-Key: i=deduce@gmail.com; a=ed25519;
 pk=Ws6hmG/zoco3lMoykbeaYjo9S7a6sDddQY8EALjp9cM=
X-Endpoint-Received: by B4 Relay for deduce@gmail.com/default with auth_id=1106
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When __within_kprobe_blacklist(addr) returns false,
within_kprobe_blacklist() resolves @addr via lookup_symbol_name(),
strips any '.' suffix, and re-checks the base symbol.

If @addr belongs to a module with no kprobe blacklist entries
(num_kprobe_blacklist, kprobes_text_size, and noinstr_text_size are all
zero), the base symbol cannot be blacklisted by that module. Return
false right away and avoid the symbol lookup.

Signed-off-by: Lawrence Lin <deduce@gmail.com>
---
 kernel/kprobes.c | 14 ++++++++++++++
 1 file changed, 14 insertions(+)

diff --git a/kernel/kprobes.c b/kernel/kprobes.c
index f14f7ff45961..a62dc9c3c8a4 100644
--- a/kernel/kprobes.c
+++ b/kernel/kprobes.c
@@ -1767,6 +1767,20 @@ bool within_kprobe_blacklist(unsigned long addr)
 	if (__within_kprobe_blacklist(addr))
 		return true;
 
+#ifdef CONFIG_MODULES
+	/*
+	 * A suffixed symbol inside a module cannot have a blacklisted base
+	 * symbol if the module contributed no kprobe blacklist entries at all.
+	 */
+	scoped_guard(rcu) {
+		struct module *mod = __module_text_address(addr);
+
+		if (mod && !mod->num_kprobe_blacklist &&
+		    !mod->kprobes_text_size && !mod->noinstr_text_size)
+			return false;
+	}
+#endif
+
 	/* Check if the address is on a suffixed-symbol */
 	if (!lookup_symbol_name(addr, symname)) {
 		p = strchr(symname, '.');

-- 
2.56.0

