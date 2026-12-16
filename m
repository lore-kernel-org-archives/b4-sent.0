From: Zhuangzhuang Wang <3050681779@qq.com>
Date: Wed, 16 Dec 2026 05:06:46 +0000
Subject: [PATCH] landlock: Index the TSYNC threads to avoid quadratic
 lookups
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-landlock-tsync-index-v1-1-951011252e9d@qq.com>
X-B4-Tracking: v=1; b=H4sIAGUcImsC/yXMwQrCMAyA4VcZORuwxRbrq4iHmWYaHZk0UzbG3
 n1Vj9/h/xcwLsIGp2aBwh8xGbTC7Rqge6s3RsnV4Pc+Ou8i9q3mfqAnjjYroWjmCUM6BErHmEL
 noKavwp1Mv+358re9rw+m8fuCdd0AN07btHgAAAA=
X-Change-ID: 20261216-landlock-tsync-index-5945c98695f1
To: =?utf-8?q?Micka=C3=ABl_Sala=C3=BCn?= <mic@digikod.net>, 
 =?utf-8?q?G=C3=BCnther_Noack?= <gnoack@google.com>
Cc: Christian Brauner <brauner@kernel.org>, 
 Paul Moore <paul@paul-moore.com>, James Morris <jmorris@namei.org>, 
 Serge Hallyn <serge@hallyn.com>, linux-security-module@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Zhuangzhuang Wang <3050681779@qq.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797397605; l=6493;
 i=3050681779@qq.com; s=20261029; h=from:subject:message-id;
 bh=oZDExVbBnFi8/zzlKSY6pkgULaVlXw85rzsBDAbGh8A=;
 b=Uqgp2O0dJ+1AwJs2u3MBsvffYRfIMP0Tt9WqklX5WWSJDRDFkkUvlIvHKFFPg8QwU0IqWY+L2
 HfN2KnooFXaDLlYWAxNfiJKPYkviR9OG6M0Uu6ZQFqFh9G4SP4uPN3O
X-Developer-Key: i=3050681779@qq.com; a=ed25519;
 pk=oGgMbb1S6zGzNgE2ItK2PWjTk3iITWtu91CA5G5Czuw=
X-Endpoint-Received: by B4 Relay for 3050681779@qq.com/20261029 with auth_id=1350
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

landlock_restrict_sibling_threads() walks the thread group with
count_additional_threads() and schedule_task_work(), and both skip the
threads that are already tracked with tsync_works_contains_task(), a
linear scan.  With N sibling threads the first round of
schedule_task_work() therefore compares about N^2/2 pointers.  The
walks are serialized against exec and the other TSYNC callers
(exec_update_lock on mainline), so this time is spent while the whole
thread group is held up, and the rest of the syscall is linear in N.

Add an optional hash index of the queued tasks to struct tsync_works.
It is an open-addressed table with linear probing that is only built
once the capacity reaches TSYNC_INDEX_MIN (64) entries, so small
thread groups keep the allocation-free linear search.  The table has
at least twice as many slots as entries, is rebuilt when the array
grows, and is freed with the array.  Only entries whose task work was
successfully queued are indexed, so tsync_works_trim() has nothing to
undo, and tsync_works_index_grow() can rebuild it from works[].  It is
allocated with the same gfp flags as the works array: if that fails,
the syscall fails with -ENOMEM like the other preallocation failures.

Measured in a QEMU TCG guest (2 vCPUs) with a test that calls
landlock_restrict_self() with LANDLOCK_RESTRICT_SELF_TSYNC and N idle
sibling threads; time spent inside landlock_restrict_sibling_threads(),
3 runs each:

      N        before         after
    1600      48-60 ms       16-60 ms
    6400     0.36-0.90 s     0.10-0.21 s
   25600     8.5-10.9 s      0.53-0.72 s

The whole syscall went from 9.1-11.4 s down to 0.8-1.0 s with 25600
threads.  The Landlock selftests give the same results with and
without this patch, and a stress run that creates threads while the
sync is in progress (which exercises the index rebuild) behaves the
same with and without it.

Signed-off-by: Zhuangzhuang Wang <3050681779@qq.com>
---
Applies on v7.4-rc7 (741be8d29b7e).  On the landlock -next tree, which
already has the "landlock: serialize TSYNC without exec_update_lock"
series, <linux/hash.h> is included already; the same change without that
one line applies there without fuzz.  The timings come from a QEMU TCG
guest, so only the relative change is meaningful.
---
 security/landlock/tsync.c | 80 ++++++++++++++++++++++++++++++++++++++++++++++-
 1 file changed, 79 insertions(+), 1 deletion(-)

diff --git a/security/landlock/tsync.c b/security/landlock/tsync.c
index cfa73a2a6..64a781c71 100644
--- a/security/landlock/tsync.c
+++ b/security/landlock/tsync.c
@@ -10,6 +10,7 @@
 #include <linux/completion.h>
 #include <linux/cred.h>
 #include <linux/errno.h>
+#include <linux/hash.h>
 #include <linux/overflow.h>
 #include <linux/rcupdate.h>
 #include <linux/sched.h>
@@ -190,8 +191,67 @@ struct tsync_works {
 	struct tsync_work **works;
 	size_t size;
 	size_t capacity;
+
+	/*
+	 * Optional index of the tasks in works[], used once the linear search
+	 * of tsync_works_contains_task() gets expensive.  This is an
+	 * open-addressed hash table with linear probing, where NULL marks a
+	 * free slot.  The number of slots is a power of two, and at least
+	 * twice the number of entries, so that there is always a free slot.
+	 */
+	const struct task_struct **index;
+	size_t index_slots;
 };
 
+/*
+ * The tasks of this many threads or less are looked up with the linear
+ * search, which is cheap and needs no allocation.
+ */
+#define TSYNC_INDEX_MIN	64
+
+/*
+ * tsync_works_index_add - adds @task to an index with @slots slots
+ *
+ * There must be a free slot.
+ */
+static void tsync_works_index_add(const struct task_struct **index,
+				  size_t slots,
+				  const struct task_struct *task)
+{
+	size_t i = hash_long((unsigned long)task, ilog2(slots)) & (slots - 1);
+
+	while (index[i])
+		i = (i + 1) & (slots - 1);
+	index[i] = task;
+}
+
+/*
+ * tsync_works_index_grow - builds the index of s with room for @n entries
+ *
+ * Does nothing if the existing index is already large enough.
+ *
+ * Return: 0 on success, -ENOMEM on allocation errors.
+ */
+static int tsync_works_index_grow(struct tsync_works *s, size_t n, gfp_t flags)
+{
+	const struct task_struct **index;
+	size_t i, slots = TSYNC_INDEX_MIN;
+
+	if (n < TSYNC_INDEX_MIN || s->index_slots >= 2 * n)
+		return 0;
+	while (slots < 2 * n)
+		slots *= 2;
+	index = kvcalloc(slots, sizeof(*index), flags);
+	if (!index)
+		return -ENOMEM;
+	for (i = 0; i < s->size; i++)
+		tsync_works_index_add(index, slots, s->works[i]->task);
+	kvfree(s->index);
+	s->index = index;
+	s->index_slots = slots;
+	return 0;
+}
+
 /*
  * tsync_works_provide - provides a preallocated tsync_work for the given task
  *
@@ -298,7 +358,7 @@ static int tsync_works_grow_by(struct tsync_works *s, size_t n, gfp_t flags)
 		s->works[i] = work;
 	}
 	s->capacity = new_capacity;
-	return 0;
+	return tsync_works_index_grow(s, new_capacity, flags);
 }
 
 /*
@@ -307,8 +367,19 @@ static int tsync_works_grow_by(struct tsync_works *s, size_t n, gfp_t flags)
 static bool tsync_works_contains_task(const struct tsync_works *s,
 				      const struct task_struct *task)
 {
+	const struct task_struct **index = s->index;
 	size_t i;
 
+	if (index) {
+		size_t slots = s->index_slots;
+
+		for (i = hash_long((unsigned long)task, ilog2(slots)) & (slots - 1);
+		     index[i]; i = (i + 1) & (slots - 1))
+			if (index[i] == task)
+				return true;
+		return false;
+	}
+
 	for (i = 0; i < s->size; i++)
 		if (s->works[i]->task == task)
 			return true;
@@ -336,9 +407,12 @@ static void tsync_works_release(struct tsync_works *s)
 		kfree(s->works[i]);
 
 	kfree(s->works);
+	kvfree(s->index);
 	s->works = NULL;
+	s->index = NULL;
 	s->size = 0;
 	s->capacity = 0;
+	s->index_slots = 0;
 }
 
 /*
@@ -442,6 +516,10 @@ static bool schedule_task_work(struct tsync_works *works,
 
 			atomic_dec(&shared_ctx->num_preparing);
 			atomic_dec(&shared_ctx->num_unfinished);
+		} else if (works->index) {
+			/* Only queued entries are indexed, so trim() has nothing to undo. */
+			tsync_works_index_add(works->index, works->index_slots,
+					      ctx->task);
 		}
 	}
 

---
base-commit: 741be8d29b7ed4f9410ff8e70589e93b816f150a
change-id: 20261216-landlock-tsync-index-5945c98695f1

Best regards,
--  
Zhuangzhuang Wang <3050681779@qq.com>

