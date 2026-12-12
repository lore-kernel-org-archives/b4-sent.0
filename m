From: Pavee Zheng <pavee.zheng@gmail.com>
Date: Sat, 12 Dec 2026 18:37:54 +0800
Subject: [PATCH] mm/slab: always queue irq_work in defer_free() and
 defer_kfree_rcu()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-patch-fix-mm3-slub-defer-free-irqwork-v1-1-2ee9185b0454@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWNSw7CMAwFr1J5jSWSokZwFcQiTRwaoD+7BaSqd
 68py5HmzVtAiDMJXIoFmN5Zct8pmEMBofHdnTBHZbBHWxlrLA5+Cg2m/MW2LVFec42REjEmJpV
 5/PT8xMq709mVNroYQFsDk072n+vtzzLXDwrTLw7rugHCoR9kiQAAAA==
X-Change-ID: 20261212-patch-fix-mm3-slub-defer-free-irqwork-6a749732d7dc
To: Vlastimil Babka <vbabka@kernel.org>, Harry Yoo <harry@kernel.org>, 
 Hao Li <hao.li@linux.dev>, Christoph Lameter <cl@gentwo.org>, 
 David Rientjes <rientjes@google.com>, 
 Roman Gushchin <roman.gushchin@linux.dev>, 
 Andrew Morton <akpm@linux-foundation.org>, 
 Alexei Starovoitov <ast@kernel.org>
Cc: linux-mm@kvack.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Pavee Zheng <pavee.zheng@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797071877; l=5135;
 i=pavee.zheng@gmail.com; s=20261203; h=from:subject:message-id;
 bh=niiPw+ukvZBgXqdZqI3J6q9eixPPEY4eNtWO+dE5wUI=;
 b=BtH2E7rmpb4fHGGxNC0eRNjUM6tp++OOsLOjqxowR1HDcL7zTgyQchLGbKTlJ6fwBdxJn8kdV
 fRl8k+Mfs8nBp5zv8Adas3t+M1r6DHlRgJshBWkhlCmdAlgkcUYojN+
X-Developer-Key: i=pavee.zheng@gmail.com; a=ed25519;
 pk=tKWX/JHvHgKJscWsVefc3+t39eSysVDI8/ZkQl1Rlyo=
X-Endpoint-Received: by B4 Relay for pavee.zheng@gmail.com/20261203 with auth_id=1729
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

defer_free() and defer_kfree_rcu() disable preemption via guard(preempt)()
but can still be interrupted by an IRQ, NMI, or instrumentation handler
between llist_add() making the list non-empty and
irq_work_queue(&dpw->work) claiming the per-CPU work item.

If the interrupting context calls the same function (adding to the same
list), llist_add() sees the list already non-empty and returns false,
skipping irq_work_queue(). Once that nested call returns, another CPU
entering deferred_work_barrier() (such as from kmem_cache_destroy() or
kvfree_rcu_barrier()) can see IRQ_WORK_BUSY clear on the interrupted CPU
and return immediately while the nested caller's object is still pending on
dpw->objects or dpw->objects_by_rcu. During kmem_cache_destroy(),
__kmem_cache_shutdown() then detects remaining objects, causing
kmem_cache_destroy() to emit a WARN and leak the cache.

Call irq_work_queue(&dpw->work) unconditionally after llist_add() in both
defer_free() and defer_kfree_rcu(). irq_work_claim() uses a full-barrier
atomic_fetch_or() to set IRQ_WORK_PENDING | IRQ_WORK_BUSY, ensuring
IRQ_WORK_BUSY cannot be observed clear after defer_free() or
defer_kfree_rcu() returns until an irq_work_single() that cleared
IRQ_WORK_PENDING and executed its pairing smp_mb() after the llist_add()
has finished running deferred_percpu_work_fn(). With producers stopped
prior to the barrier, deferred_work_barrier() cannot return before all
previously deferred objects have been passed to __slab_free() or
kvfree_call_rcu() (with subsequent RCU reclamation still synchronized by
kvfree_rcu_barrier*()).

When IRQ_WORK_PENDING is already set, irq_work_claim() returns false
without re-queuing the work item or raising an extra IPI, and the normal
per-CPU sheaf fastpath is untouched.

Fixes: af92793e52c3 ("slab: Introduce kmalloc_nolock() and kfree_nolock().")
Fixes: 3bc999d944b3 ("mm/slab: introduce kfree_rcu_nolock()")
Cc: stable@vger.kernel.org
Signed-off-by: Pavee Zheng <pavee.zheng@gmail.com>
---
This issue was investigated and the patch drafted with the assistance of
an AI coding assistant, and the change has been reviewed and verified by
the submitter.

Testing:
- Built arm64 kernel with CONFIG_KASAN=y, CONFIG_PROVE_LOCKING=y,
  CONFIG_DEBUG_ATOMIC_SLEEP=y, CONFIG_SLUB_DEBUG=y,
  CONFIG_SLUB_RCU_DEBUG=y, and CONFIG_SLUB_KUNIT_TEST=m (also
  compile-tested CONFIG_KVFREE_RCU_BATCHED=n) and booted under QEMU
  (4 vCPUs).
- Unpatched (slab/for-next 634df9537f52): an out-of-tree kprobe-assisted
  SMP test module hooking irq_work_queue() entry to deterministically hit
  the nested re-entry window reproduced deferred_work_barrier() returning
  prematurely and triggering "Slab cache still has objects" WARNs in
  kmem_cache_destroy() on both default and slab_tiny=1 boots.
- Patched: the exact same kprobe-assisted tests passed (0 failures across
  default and slab_tiny=1), and module-built slub_kunit.ko passed 9/9
  tests on both default and slab_tiny=1 boots with zero KASAN or lockdep
  warnings.
- Scope note: reproduction used an out-of-tree kprobe to inject the
  nested re-entry; bare-metal cycle benchmarks, PREEMPT_RT runtime
  testing, and KCSAN were not run. If the extra irq_work_claim()
  atomic_fetch_or() on batched slowpath frees (e.g. slab_tiny or
  cross-NUMA kfree_rcu_nolock bursts) is a concern, an alternative is
  gating irq_work_queue(&dpw->work) with !irq_work_is_pending(&dpw->work)
  (relying on llist_add()'s full barrier paired with irq_work_single()'s
  smp_mb()).
---
 mm/slub.c | 16 ++++++++++++----
 1 file changed, 12 insertions(+), 4 deletions(-)

diff --git a/mm/slub.c b/mm/slub.c
index f0ba388d573a..cd80b5d7f754 100644
--- a/mm/slub.c
+++ b/mm/slub.c
@@ -6659,8 +6659,15 @@ static void defer_free(struct kmem_cache *s, void *head)
 	head = kasan_reset_tag(head);
 
 	dpw = this_cpu_ptr(&deferred_percpu_work);
-	if (llist_add(head + s->offset, &dpw->objects))
-		irq_work_queue(&dpw->work);
+	/*
+	 * Queue irq_work unconditionally: an interrupting IRQ/NMI may add an
+	 * object after llist_add() here makes the list non-empty and before
+	 * irq_work_queue() claims the work. If that nested call skipped
+	 * queuing, deferred_work_barrier() could observe the work as idle and
+	 * return before the object is processed.
+	 */
+	llist_add(head + s->offset, &dpw->objects);
+	irq_work_queue(&dpw->work);
 }
 
 void defer_kfree_rcu(struct kvfree_rcu_head *head)
@@ -6670,8 +6677,9 @@ void defer_kfree_rcu(struct kvfree_rcu_head *head)
 	guard(preempt)();
 
 	dpw = this_cpu_ptr(&deferred_percpu_work);
-	if (llist_add((struct llist_node *)head, &dpw->objects_by_rcu))
-		irq_work_queue(&dpw->work);
+	/* See comment in defer_free(). */
+	llist_add((struct llist_node *)head, &dpw->objects_by_rcu);
+	irq_work_queue(&dpw->work);
 }
 
 /* Must be called before flush_rcu_sheaves_on_cache() */

---
base-commit: 634df9537f520b325d7da52eb50acb2360f7ee4c
change-id: 20261212-patch-fix-mm3-slub-defer-free-irqwork-6a749732d7dc

Best regards,
--  
Pavee Zheng <pavee.zheng@gmail.com>

