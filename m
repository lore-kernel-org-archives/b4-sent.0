From: Pavee Zheng <pavee.zheng@gmail.com>
Date: Sat, 12 Dec 2026 18:16:48 +0800
Subject: [PATCH] perf/core: Keep context pinned until owner_entry is linked
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-patch-fix-kern1-perf-remove-on-exec-v1-1-6c8875d3c872@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXNwQrCMBCE4Vcpe3bBhGLUVxEP7WZqo5iETVsKp
 e9u1ON3mH82KtCAQtdmI8USSkixwhwakrGLD3Dw1WSP9mSssZy7SUYewsovaDScoQMr3mkBp8h
 YIdw679CfXXvxQrWUFXXwe7nd/y5z/4RM3zTt+wftNplshwAAAA==
X-Change-ID: 20261212-patch-fix-kern1-perf-remove-on-exec-47d7eb8749dc
To: Peter Zijlstra <peterz@infradead.org>, Ingo Molnar <mingo@redhat.com>, 
 Arnaldo Carvalho de Melo <acme@kernel.org>, 
 Namhyung Kim <namhyung@kernel.org>, Mark Rutland <mark.rutland@arm.com>, 
 Alexander Shishkin <alexander.shishkin@linux.intel.com>, 
 Jiri Olsa <jolsa@kernel.org>, Ian Rogers <irogers@google.com>, 
 Adrian Hunter <adrian.hunter@intel.com>, 
 James Clark <james.clark@linaro.org>, Marco Elver <elver@google.com>
Cc: Phat Dinh <phatdt1116@gmail.com>, linux-perf-users@vger.kernel.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Pavee Zheng <pavee.zheng@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797070609; l=5817;
 i=pavee.zheng@gmail.com; s=20261203; h=from:subject:message-id;
 bh=mWEzPkxXAZ74eiyQnpwOH10m8YE+IKPdz98dpNYLnzE=;
 b=BAXiBomQpYI83PmgfKfpdbpW5pKq0oJRABiSXr92xNBSExJDxr4b1Xr+YPczCqzWI7U2kC/7N
 jTAadLFrFGZA9gcaP6K1Oz6LdwS7VcmEHGpxQ41n+jk/I2471xOIE+X
X-Developer-Key: i=pavee.zheng@gmail.com; a=ed25519;
 pk=tKWX/JHvHgKJscWsVefc3+t39eSysVDI8/ZkQl1Rlyo=
X-Endpoint-Received: by B4 Relay for pavee.zheng@gmail.com/20261203 with auth_id=1729
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

perf_event_open() holds task->signal->exec_update_lock until after
event->owner_entry is linked onto current->perf_event_list (as fixed for
the direct target-exec race by commit 4aa81df6bb45 ("perf/core: Fix UAF
from remove_on_exec with perf_event_open()")), but still calls
perf_unpin_context(ctx) before unlocking ctx->mutex and linking
event->owner_entry.

Once ctx->mutex is released with ctx->pin_count == 0, the target task can
concurrently fork() a child that inherits the event into a cloned child
context, fast-swap contexts with that child in
perf_event_context_sched_out() via context_equiv(), and let the child call
execve(). Because the forked child has its own signal_struct, its
exec_update_lock is not held by perf_event_open():

  Opener                          Target / forked child
  ------                          ---------------------
  perf_install_in_context(ctx, ev)
  perf_unpin_context(ctx)
  mutex_unlock(&ctx->mutex)
                                  target: fork() -> child inherits ctx
                                  sched: context_equiv() swaps ctx to child
                                  child: execve()
                                    perf_event_remove_on_exec(ctx)
                                      perf_remove_from_owner(ev)
                                        list_del_init(&ev->owner_entry)
                                        ev->owner = NULL
  mutex_lock(&current->perf_event_mutex)
  list_add_tail(&ev->owner_entry,
                &current->perf_event_list)
  mutex_unlock(&current->perf_event_mutex)

Because perf_event_alloc() does not initialize event->owner_entry,
list_del_init() in perf_remove_from_owner() operates on NULL pointers,
causing list_del corruption under CONFIG_DEBUG_LIST or a NULL pointer
dereference otherwise. Moreover, perf_remove_from_owner() clears
event->owner before perf_event_open() adds event->owner_entry to
current->perf_event_list; when the returned fd is closed, perf_release()
observes a NULL event->owner, skips unlinking owner_entry, and frees the
event while it remains linked on current->perf_event_list, leading to a
use-after-free in subsequent list walks such as perf_event_task_enable()
or perf_event_exit_task().

Move perf_unpin_context(ctx) after linking event->owner_entry under
current->perf_event_mutex. Keeping ctx pinned prevents context_equiv()
from swapping ctx to another task during owner publication while
preserving the perf_event_mutex -> ctx->mutex lock order and keeping ctx
referenced by the installed event. Also initialize event->owner_entry in
perf_event_alloc() alongside the other list heads.

Fixes: 2e498d0a74e5 ("perf: Add support for event removal on exec")
Cc: stable@vger.kernel.org
Signed-off-by: Pavee Zheng <pavee.zheng@gmail.com>
---
This issue was investigated and the patch drafted with the assistance of
an AI coding assistant, and the change has been reviewed and verified by
the submitter.

Testing:
- Built arm64 kernel with CONFIG_KASAN=y, CONFIG_DEBUG_LIST=y,
  CONFIG_LIST_HARDENED=y, CONFIG_PROVE_LOCKING=y, and
  CONFIG_DEBUG_ATOMIC_SLEEP=y and booted under QEMU (4 vCPUs).
- Unpatched (tip/perf/urgent 4ce5a917c2c0): pure-userspace reproducer
  (perf_event_open(inherit=1, remove_on_exec=1) racing fork() +
  context_equiv() swap + execve() + close() + prctl()) reliably triggered
  list_del corruption in perf_remove_from_owner() followed by a KASAN
  slab-use-after-free in perf_event_ctx_lock_nested().
- Patched: 300/300 race iterations plus remove_on_exec, group event,
  prctl(), error-path, and owner-exit checks passed with zero KASAN,
  DEBUG_LIST, or lockdep warnings.
- Scope note: runtime testing was performed on arm64 QEMU only; x86_64
  runtime testing and the full perf selftest suite were not run.
---
 kernel/events/core.c | 15 +++++++++------
 1 file changed, 9 insertions(+), 6 deletions(-)

diff --git a/kernel/events/core.c b/kernel/events/core.c
index 0b015a868df6..9a8dc43fd205 100644
--- a/kernel/events/core.c
+++ b/kernel/events/core.c
@@ -13605,6 +13605,7 @@ perf_event_alloc(struct perf_event_attr *attr, int cpu,
 	init_event_group(event);
 	INIT_LIST_HEAD(&event->rb_entry);
 	INIT_LIST_HEAD(&event->active_entry);
+	INIT_LIST_HEAD(&event->owner_entry);
 	INIT_LIST_HEAD(&event->addr_filters.list);
 	INIT_HLIST_NODE(&event->hlist_entry);
 	INIT_LIST_HEAD(&event->pmu_list);
@@ -14488,21 +14489,23 @@ SYSCALL_DEFINE5(perf_event_open,
 	event->owner = current;
 
 	perf_install_in_context(ctx, event, event->cpu);
-	perf_unpin_context(ctx);
 
 	mutex_unlock(&ctx->mutex);
 
 	/*
-	 * Publish the event on the owner's list before dropping
-	 * exec_update_lock. Otherwise a concurrent exec() can run
-	 * perf_event_remove_on_exec() and clear event->owner before
-	 * owner_entry is linked, leaving an ownerless event on
-	 * current->perf_event_list that perf_release() won't unlink.
+	 * Publish the event on the owner's list before unpinning @ctx and
+	 * dropping exec_update_lock. Otherwise a concurrent fork() and
+	 * context_equiv() fast-swap can move @ctx to a child task whose
+	 * exec() is not serialized by @task->signal->exec_update_lock,
+	 * allowing perf_event_remove_on_exec() to clear event->owner before
+	 * owner_entry is linked.
 	 */
 	mutex_lock(&current->perf_event_mutex);
 	list_add_tail(&event->owner_entry, &current->perf_event_list);
 	mutex_unlock(&current->perf_event_mutex);
 
+	perf_unpin_context(ctx);
+
 	if (task) {
 		up_read(&task->signal->exec_update_lock);
 		put_task_struct(task);

---
base-commit: 4ce5a917c2c09bdf0891365634514a9461629045
change-id: 20261212-patch-fix-kern1-perf-remove-on-exec-47d7eb8749dc

Best regards,
--  
Pavee Zheng <pavee.zheng@gmail.com>

