From: Dickson Wu <dickson.wu@certik.com>
Date: Sun, 06 Dec 2026 22:00:18 +0000
Subject: [PATCH 6.6.y] mm/slab: sample slab_state once in
 kmem_cache_destroy()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-slab-66c-v1-1-2eb068a9f5c6@certik.com>
X-B4-Tracking: v=1; b=H4sIAPHaFWsC/zWMQQrCMBAAv1L27NY2lqB+pXjIJhsbKYlkqyilf
 zdRPM4wzArCObDAuVkh8zNISLFAv2vATiZeGYMrDKpTuledRpkNodYWyfoT+8PR0TBAye+ZfXh
 9VyPoVrdvuPy0POjGdqmbGpIRRsom2qkq4eiWlGasfv/fw7Z9ACJ3R/ucAAAA
X-Change-ID: 20261206-slab-66c-bcf9ef38db44
In-Reply-To: <2026110450-golf-tricolor-c37d@gregkh>
References: <2026110450-golf-tricolor-c37d@gregkh>
To: stable@vger.kernel.org
Cc: Imre Kaloz <kaloz@kernel.org>, Harry Yoo <harry@kernel.org>, 
 azpijr@gmail.com, Vlastimil Babka <vbabka@kernel.org>, linux-mm@kvack.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796594417; l=5023;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=kH9U0y1boyOqKUcesIWjONPpukxJ+oj2ERYDa79MryA=;
 b=qDiofRLQ3pxideHps2HL9/iJKOYfU3j9Y2j79TH2FKY6cUbvp4/Ak5k9TTc9qBop6/vOso8ke
 YV0w9zvnaRfCmaFY3CLPbBS3GD3NWIqP8kOcOnLSprDAfI0AJ5MWGvH
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Imre Kaloz <kaloz@kernel.org>

commit 088bfdc0d7947d623f4899b9011c866e4445074d upstream.

kmem_cache_release() tests slab_state >= FULL after kmem_cache_destroy()
has dropped slab_mutex and unlinked the cache, and for a
SLAB_TYPESAFE_BY_RCU cache after rcu_barrier(). If slab_late_init() runs
before that test it sets slab_state to FULL but skips the unlinked cache,
which never got a sysfs entry, so sysfs_slab_release() calls kobject_put()
on a kobject that was never initialized:

  WARNING: lib/kobject.c:734 at kobject_put+0x64/0x2c0, CPU#1: kworker/u8:3/55
  kobject: '(null)' ((____ptrval____)): is not initialized, yet kobject_put() is being called.
  refcount_t: underflow; use-after-free.
  kobject_put+0x64/0x2c0
  sysfs_slab_release+0xc/0x20
  kmem_cache_destroy+0x104/0x1e0
  bioset_exit+0x13c/0x1e0
  disk_release+0x54/0x140
  put_disk+0x18/0x40
  floppy_async_init+0xbec/0xd10

slab_state >= FULL asks whether the cache has a kobject, which cache
creation skips while slab_state <= UP. UP is the state just below FULL,
so a false sample cannot skip a kobject_put() that was owed.

Seen on sparc64 at boot, where the asynchronous floppy init tears down
its bio slab while the late initcalls are running.

Sample slab_state once, under slab_mutex which slab_late_init() holds
when it sets FULL, and use the result for both the unlink and the
release.

The history of this problem dates back to v3.2:

  Commit 69cb8e6b7c29 ("slub: free slabs without holding locks") in
  v3.2 moved sysfs_slab_remove() outside slub_lock and introduced
  a race condition between kmem_cache_destroy() and slab_sysfs_init().

  Commit 945cf2b6199be ("mm/sl[aou]b: Extract a common function for
  kmem_cache_destroy") in v3.7 accidentally closed the race while
  extracting a common implementation for kmem_cache_destroy().

  Commit 5413dfba88d6 ("slub: drop mutex before deleting sysfs entry")
  in v3.8 re-opened the race by dropping slab_mutex around
  sysfs_slab_remove() in __kmem_cache_shutdown(), to avoid a lockdep
  splat between slab_mutex and the sysfs lock.

  Commit 657dc2f97220 ("slab: remove synchronous rcu_barrier() call in
  memcg cache release path") in v4.11 shifted from synchronous
  rcu_barrier() to asynchronous RCU work for SLAB_TYPESAFE_BY_RCU caches.
  That commit, again, accidentally closed the race by moving
  sysfs_slab_release() to shutdown_cache(), but only for
  !SLAB_TYPESAFE_BY_RCU caches because destruction of
  SLAB_TYPESAFE_BY_RCU caches is done in an RCU work.

  Commit 0495e337b703 ("mm/slab_common: Deleting kobject in
  kmem_cache_destroy() without holding slab_mutex/cpu_hotplug_lock") in
  v6.0 re-introduced the race for !SLAB_TYPESAFE_BY_RCU caches.

Fixes: 69cb8e6b7c29 ("slub: free slabs without holding locks")
Fixes: 5413dfba88d6 ("slub: drop mutex before deleting sysfs entry")
Fixes: 0495e337b703 ("mm/slab_common: Deleting kobject in kmem_cache_destroy() without holding slab_mutex/cpu_hotplug_lock")
Cc: stable@vger.kernel.org
Signed-off-by: Imre Kaloz <kaloz@kernel.org>
Reviewed-by: Jose A. Perez de Azpillaga <azpijr@gmail.com>
Reviewed-by: Harry Yoo (Meta) <harry@kernel.org>
Link: https://patch.msgid.link/20261014150844.8536-1-kaloz@kernel.org
Reviewed-by: Vlastimil Babka (SUSE) <vbabka@kernel.org>
Signed-off-by: Harry Yoo (Meta) <harry@kernel.org>
[ adapted to 6.6.y: guard sysfs teardown with kobject state bits ]
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
6.6.y still frees SLAB_TYPESAFE_BY_RCU caches from an async worker,
so a slab_state sample taken in kmem_cache_destroy() cannot follow the
cache to its release. Instead, the two sysfs helpers check the
per-cache kobject state, which does not change once the cache is off
slab_caches. Caches destroyed before FULL keep the 6.6 behaviour.

Tested on v6.6.164:
- x86_64 allmodconfig W=1 build of mm/slab_common.o and mm/slub.o,
  base vs patched, no new warnings
- booted base and patched kernels under QEMU/KVM: /sys/kernel/slab
  present and all six slub_test KUnit cases pass on both. The
  boot-time race with slab_late_init() was not exercised at runtime.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.
---
 mm/slub.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/mm/slub.c b/mm/slub.c
index 4ada836b8e972..b900ce7b689c8 100644
--- a/mm/slub.c
+++ b/mm/slub.c
@@ -6239,13 +6239,13 @@ static int sysfs_slab_add(struct kmem_cache *s)
 
 void sysfs_slab_unlink(struct kmem_cache *s)
 {
-	if (slab_state >= FULL)
+	if (s->kobj.state_in_sysfs)
 		kobject_del(&s->kobj);
 }
 
 void sysfs_slab_release(struct kmem_cache *s)
 {
-	if (slab_state >= FULL)
+	if (s->kobj.state_initialized)
 		kobject_put(&s->kobj);
 }
 

---
base-commit: 5988c32aec6c8c13172e7cbec889a6f68e1baf6c
change-id: 20261206-slab-66c-bcf9ef38db44

Best regards,
--  
Dickson Wu <dickson.wu@certik.com>

