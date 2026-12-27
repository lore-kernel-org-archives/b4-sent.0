From: Dmitry Bakhmatov <desmitry@gmail.com>
Date: Sun, 27 Dec 2026 10:59:38 +0500
Subject: [PATCH] module: load codetags before parsing parameters
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-module-codetag-params-v1-1-f1d036a153fc@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ6CQAxA0auQrm0CjULwKsZF6VQoEYZMwZgQ7
 u6oy7f4fwfXZOpwLXZI+jK3OGdUpwJk4LlXtJANVFJdETU4xbA9FSUGXbnHhRNPjmeuqb00FEQ
 6yO2S9GHv3/d2/9u3blRZvzM4jg+QuGPdeQAAAA==
X-Change-ID: 20261227-module-codetag-params-4a629572dccb
To: Luis Chamberlain <mcgrof@kernel.org>, Petr Pavlu <petr.pavlu@suse.com>, 
 Daniel Gomez <da.gomez@kernel.org>, Sami Tolvanen <samitolvanen@google.com>, 
 Aaron Tomlin <atomlin@atomlin.com>, Suren Baghdasaryan <surenb@google.com>, 
 Andrew Morton <akpm@linux-foundation.org>
Cc: Kent Overstreet <kent.overstreet@linux.dev>, Hao Ge <hao.ge@linux.dev>, 
 linux-mm@kvack.org, linux-modules@vger.kernel.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Dmitry Bakhmatov <desmitry@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798351178; l=3333;
 i=desmitry@gmail.com; s=20261226; h=from:subject:message-id;
 bh=rDSfPgSC+bHgCI7SUM+RVvJ64oHj3VBXfuZLy7jy0Vc=;
 b=EFrQMsSlAeWKydFhF/C9MHI2xY8tjqYeExUC9Tf0MULva7K7Fyf2dZGGOFg6PSDbJt+hEU6Dk
 bClMWvfHJC2CUmz3ZmnxM1RoE0Fzxv1OZhHsRFeXZ1yRBnrFvDtDBI0
X-Developer-Key: i=desmitry@gmail.com; a=ed25519;
 pk=lJv59z4AIW1AfI0D9dlxK1pliw24aDiWFTmi63+OrQI=
X-Endpoint-Received: by B4 Relay for desmitry@gmail.com/20261226 with auth_id=2000
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The callback of a module parameter may allocate memory. With memory
allocation profiling enabled, the allocation is accounted to a tag of the
module, but load_module() calls parse_args() before codetag_load_module()
allocates the per-CPU counters of the tags. The kernel then writes through
a NULL per-CPU pointer:

  BUG: unable to handle page fault for address: ffff88809db24008
  RIP: 0010:__alloc_tagging_slab_alloc_hook+0xf7/0x130
  Call Trace:
   __kmalloc_noprof+0x17c/0x190
   quirks_param_set+0xd7/0x340 [nvme]
   parse_args+0x12c/0x260
   load_module+0x168a/0x1890

This one is nvme.quirks= with nvme built as a module. When it happens in
the initramfs, the machine doesn't find its root disk.

Load the codetags right before parse_args(). Unload them when one of the
steps that follow fails; that wasn't needed as long as
codetag_load_module() came last.

Fixes: 12ca42c23775 ("alloc_tag: allocate percpu counters for module tags dynamically")
Cc: stable@vger.kernel.org
Assisted-by: Claude:claude-opus-5-6
Signed-off-by: Dmitry Bakhmatov <desmitry@gmail.com>
---
Tested with 7.4.0 in QEMU, before and after: nvme.quirks=, and a small
module with a parameter that allocates. Loading, a bad second parameter,
a failing init function, loading again and unloading all work now.

A callback that frees its memory in .free is still reported as "has N
allocated at module unload", because free_module() unloads the codetags
before it calls module_destroy_params(). The same happens today when such a
parameter is written through sysfs, so I left that alone.

Found when a laptop didn't boot with nvme.quirks=. Investigated and written
with the help of Claude Code (Opus 5.6 Max).
---
 kernel/module/main.c | 13 ++++++-------
 1 file changed, 6 insertions(+), 7 deletions(-)

diff --git a/kernel/module/main.c b/kernel/module/main.c
index 3fda27a55a..367f4a75fd 100644
--- a/kernel/module/main.c
+++ b/kernel/module/main.c
@@ -3616,6 +3616,11 @@ static int load_module(struct load_info *info, const char __user *uargs,
 	if (err)
 		goto bug_cleanup;
 
+	/* Parsing args may allocate memory in the module, so do this first. */
+	err = codetag_load_module(mod);
+	if (err)
+		goto coming_cleanup;
+
 	mod->async_probe_requested = async_probe;
 
 	/* Module is ready to execute: parsing args may do that. */
@@ -3643,10 +3648,6 @@ static int load_module(struct load_info *info, const char __user *uargs,
 			goto sysfs_cleanup;
 	}
 
-	err = codetag_load_module(mod);
-	if (err)
-		goto livepatch_cleanup;
-
 	/* Get rid of temporary copy. */
 	free_copy(info, flags);
 
@@ -3655,14 +3656,12 @@ static int load_module(struct load_info *info, const char __user *uargs,
 
 	return do_init_module(mod);
 
- livepatch_cleanup:
-	if (is_livepatch_module(mod))
-		free_module_elf(mod);
  sysfs_cleanup:
 	mod_sysfs_teardown(mod);
  coming_cleanup:
 	mod->state = MODULE_STATE_GOING;
 	module_destroy_params(mod->kp, mod->num_kp);
+	codetag_unload_module(mod);
 	blocking_notifier_call_chain(&module_notify_list,
 				     MODULE_STATE_GOING, mod);
 	klp_module_going(mod);

---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261227-module-codetag-params-4a629572dccb

Best regards,
--  
Dmitry Bakhmatov <desmitry@gmail.com>

