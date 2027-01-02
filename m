From: Fedor Truntsev <ftruncev@gmail.com>
Date: Sat, 02 Jan 2027 05:23:07 -0600
Subject: [PATCH v3] fanotify: replace access_waitq with
 wait_var_event_state and hash access_list
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-fanotify-perm-scale-v3-1-618a41eb1709@gmail.com>
X-B4-Tracking: v=1; b=H4sIABreOGsC/32NTQqDMBBGryKz7hQTW/9WvUdxEceJDqiRRKQi3
 r2pB+jyPfjed0BgLxygTg7wvEkQN0fIbgnQYOaeUbrIoFNdpCpVaM3sVrE7LuwnDGRGxodRpX1
 mBVVKQ1wunq18ruq7iTxIWJ3fr5NN/+z/3qZRYdV2Oi+pzYnMq5+MjHdyEzTneX4BsNZtaLYAA
 AA=
To: jack@suse.cz, amir73il@gmail.com
Cc: linux-fsdevel@vger.kernel.org, lkp@intel.com, 
 linux-kernel@vger.kernel.org, matt@bobrowski.net, 
 Fedor Truntsev <ftruncev@gmail.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798888986; l=14042;
 i=ftruncev@gmail.com; s=20270101; h=from:subject:message-id;
 bh=TNAxvS3UeoFVM73cfhm8COEzKkMMoSuCG60kZYRyOvo=;
 b=5XivrVkfB9avegox+Aqrl6MW5eYrysmoWyMZOl5+Zw2ZA7HNCOA/B+j5uYV/W1pET5t8bCPFk
 Tvz4fTgmWF9DnnTX6KQVI8V7HJqubVirgZUbpy+9u+2LzrbTLgMofnn
X-Developer-Key: i=ftruncev@gmail.com; a=ed25519;
 pk=gOiF6ZDBg7UvEnd2gP8u7/MWbBAQrRWPdd7GOrA51t4=
X-Endpoint-Received: by B4 Relay for ftruncev@gmail.com/20270101 with auth_id=2089
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Fanotify permission event handling currently has two O(N^2) bottlenecks
under concurrent FAN_OPEN_PERM / FAN_OPEN_EXEC_PERM / FAN_ACCESS_PERM /
FAN_PRE_ACCESS workloads:

1. Every waiting task sleeps non-exclusively on
   group->fanotify_data.access_waitq, and every single response in
   finish_permission_event() calls wake_up(&access_waitq), waking all N
   blocked threads on every response (N*(N-1)/2 spurious wakeups).
2. process_access_response() linearly walks
   group->fanotify_data.access_list under group->notification_lock to
   match event->fd, degrading to O(N^2) when multi-threaded responders
   answer out of order.

Replace access_waitq with per-event wait_var_event_state() /
wake_up_var(&event->state) using smp_load_acquire() paired with
smp_store_release() + smp_mb(). Because wake_up_var() hashes only the
address without dereferencing it, waking after dropping
notification_lock is UAF-safe even if the waiter immediately frees the
event. Convert unlocked-read state stores (FAN_EVENT_REPORTED /
FAN_EVENT_CANCELED) to WRITE_ONCE() for KCSAN hygiene.

For O(1) fd lookup, add a 256-bucket access_hash allocated only for
FSNOTIFY_PRIO_CONTENT / FSNOTIFY_PRIO_PRE_CONTENT groups when
CONFIG_FANOTIFY_ACCESS_PERMISSIONS is enabled (zero overhead for normal
groups), reusing the already-existing unused event->fae.merge_list node
(zero bytes added to struct fanotify_perm_event). Keep access_list for
perm_group_watchdog() and fanotify_release(), and pick the tail-most
matching entry in the hash bucket to preserve FIFO ordering if userspace
reuses an fd before responding.

Tested on Linux 7.4.0 x86_64 KVM (AMD Ryzen 9 7950X, 4 vCPU, LOCKDEP=y,
0 lockdep warnings) with 256 concurrent threads each performing 4
FAN_OPEN_PERM opens (1,024 total) answered in LIFO batches:

  Before: 656.92 ms
  After:   66.90 ms (9.82x faster)

Signed-off-by: Fedor Truntsev <ftruncev@gmail.com>
---
Changes in v3:
- Move fanotify_access_hash_bucket() and FANOTIFY_ACCESS_HTABLE_* macros
  from fanotify.h into fanotify_user.c to fix CONFIG_FANOTIFY=n build
  errors via fs/notify/fdinfo.c (Reported-by: kernel test robot
  <lkp@intel.com>).
- Compile-verified W=1 across CONFIG_FANOTIFY=y/n and
  CONFIG_FANOTIFY_ACCESS_PERMISSIONS=y/n.
- Link to v2: https://lore.kernel.org/r/20270101-fanotify-perm-scale-v2-1-9bd268cb6cca@gmail.com

Changes in v2:
- Resend via b4 to prevent Gmail line-wrapping of diff hunk headers.
---
 fs/notify/fanotify/fanotify.c      |  19 +++++--
 fs/notify/fanotify/fanotify.h      |   2 +-
 fs/notify/fanotify/fanotify_user.c | 108 ++++++++++++++++++++++++++++---------
 include/linux/fsnotify_backend.h   |   3 +-
 4 files changed, 102 insertions(+), 30 deletions(-)

diff --git a/fs/notify/fanotify/fanotify.c b/fs/notify/fanotify/fanotify.c
index 5cff9423a..2b473fff2 100644
--- a/fs/notify/fanotify/fanotify.c
+++ b/fs/notify/fanotify/fanotify.c
@@ -10,6 +10,7 @@
 #include <linux/sched/signal.h>
 #include <linux/types.h>
 #include <linux/wait.h>
+#include <linux/wait_bit.h>
 #include <linux/audit.h>
 #include <linux/sched/mm.h>
 #include <linux/statfs.h>
@@ -212,6 +213,15 @@ static int fanotify_merge(struct fsnotify_group *group,
 	return 0;
 }
 
+static bool fanotify_perm_event_answered(struct fanotify_perm_event *event)
+{
+	/*
+	 * Pairs with smp_store_release() in finish_permission_event() to
+	 * ensure event->response and event->audit_rule are visible.
+	 */
+	return smp_load_acquire(&event->state) == FAN_EVENT_ANSWERED;
+}
+
 /*
  * Wait for response to permission event. The function also takes care of
  * freeing the permission event (or offloads that in case the wait is canceled
@@ -227,9 +237,9 @@ static int fanotify_get_response(struct fsnotify_group *group,
 
 	pr_debug("%s: group=%p event=%p\n", __func__, group, event);
 
-	ret = wait_event_state(group->fanotify_data.access_waitq,
-				  event->state == FAN_EVENT_ANSWERED,
-				  (TASK_KILLABLE|TASK_FREEZABLE));
+	ret = wait_var_event_state(&event->state,
+				   fanotify_perm_event_answered(event),
+				   (TASK_KILLABLE | TASK_FREEZABLE));
 
 	/* Signal pending? */
 	if (ret < 0) {
@@ -237,7 +247,7 @@ static int fanotify_get_response(struct fsnotify_group *group,
 		/* Event reported to userspace and no answer yet? */
 		if (event->state == FAN_EVENT_REPORTED) {
 			/* Event will get freed once userspace answers to it */
-			event->state = FAN_EVENT_CANCELED;
+			WRITE_ONCE(event->state, FAN_EVENT_CANCELED);
 			spin_unlock(&group->notification_lock);
 			return ret;
 		}
@@ -1026,6 +1036,7 @@ static void fanotify_free_group_priv(struct fsnotify_group *group)
 {
 	put_user_ns(group->user_ns);
 	kfree(group->fanotify_data.merge_hash);
+	kfree(group->fanotify_data.access_hash);
 	if (group->fanotify_data.ucounts)
 		dec_ucount(group->fanotify_data.ucounts,
 			   UCOUNT_FANOTIFY_GROUPS);
diff --git a/fs/notify/fanotify/fanotify.h b/fs/notify/fanotify/fanotify.h
index d817a8bf6..a1809c4bd 100644
--- a/fs/notify/fanotify/fanotify.h
+++ b/fs/notify/fanotify/fanotify.h
@@ -267,7 +267,7 @@ enum fanotify_event_type {
 
 struct fanotify_event {
 	struct fsnotify_event fse;
-	struct hlist_node merge_list;	/* List for hashed merge */
+	struct hlist_node merge_list;	/* List for hashed merge or access_hash */
 	u32 mask;
 	struct {
 		unsigned int type : FANOTIFY_EVENT_TYPE_BITS;
diff --git a/fs/notify/fanotify/fanotify_user.c b/fs/notify/fanotify/fanotify_user.c
index 50ad8490c..68d995b77 100644
--- a/fs/notify/fanotify/fanotify_user.c
+++ b/fs/notify/fanotify/fanotify_user.c
@@ -13,6 +13,7 @@
 #include <linux/syscalls.h>
 #include <linux/slab.h>
 #include <linux/types.h>
+#include <linux/wait_bit.h>
 #include <linux/uaccess.h>
 #include <linux/uio.h>
 #include <linux/compat.h>
@@ -28,6 +29,20 @@
 #include "../fdinfo.h"
 #include "fanotify.h"
 
+/*
+ * Use 256 size hash table to speed up permission response lookup by fd.
+ */
+#define FANOTIFY_ACCESS_HTABLE_BITS	(8)
+#define FANOTIFY_ACCESS_HTABLE_SIZE	BIT(FANOTIFY_ACCESS_HTABLE_BITS)
+#define FANOTIFY_ACCESS_HTABLE_MASK	(FANOTIFY_ACCESS_HTABLE_SIZE - 1)
+
+static inline struct hlist_head *
+fanotify_access_hash_bucket(struct fsnotify_group *group, int fd)
+{
+	return &group->fanotify_data.access_hash[fd &
+						 FANOTIFY_ACCESS_HTABLE_MASK];
+}
+
 #define FANOTIFY_DEFAULT_MAX_EVENTS	16384
 #define FANOTIFY_OLD_DEFAULT_MAX_MARKS	8192
 #define FANOTIFY_DEFAULT_MAX_GROUPS	128
@@ -346,7 +361,7 @@ static struct fanotify_event *get_one_event(struct fsnotify_group *group,
 	 */
 	fsnotify_remove_first_event(group);
 	if (fanotify_is_perm_event(event->mask))
-		FANOTIFY_PERM(event)->state = FAN_EVENT_REPORTED;
+		WRITE_ONCE(FANOTIFY_PERM(event)->state, FAN_EVENT_REPORTED);
 	if (fanotify_is_hashed_event(event->mask))
 		fanotify_unhash_event(group, event);
 out:
@@ -401,8 +416,8 @@ static int process_access_response_info(struct iov_iter *from,
 }
 
 /*
- * Finish processing of permission event by setting it to ANSWERED state and
- * drop group->notification_lock.
+ * Finish processing of permission event by setting it to ANSWERED state,
+ * dropping group->notification_lock, and waking the waiting task.
  */
 static void finish_permission_event(struct fsnotify_group *group,
 				    struct fanotify_perm_event *event, u32 response,
@@ -416,13 +431,25 @@ static void finish_permission_event(struct fsnotify_group *group,
 	if (response & FAN_INFO)
 		memcpy(&event->audit_rule, friar, sizeof(*friar));
 
-	if (event->state == FAN_EVENT_CANCELED)
+	if (event->state == FAN_EVENT_CANCELED) {
 		destroy = true;
-	else
-		event->state = FAN_EVENT_ANSWERED;
+	} else {
+		/* Pairs with smp_load_acquire() in fanotify_get_response(). */
+		smp_store_release(&event->state, FAN_EVENT_ANSWERED);
+	}
 	spin_unlock(&group->notification_lock);
-	if (destroy)
+	if (destroy) {
 		fsnotify_destroy_event(group, &event->fae.fse);
+	} else {
+		/*
+		 * Pairs with prepare_to_wait_event() + smp_load_acquire() in
+		 * fanotify_get_response(). wake_up_var() hashes &event->state
+		 * without dereferencing it, so it is safe even if the waiter
+		 * observes FAN_EVENT_ANSWERED and frees @event concurrently.
+		 */
+		smp_mb();
+		wake_up_var(&event->state);
+	}
 }
 
 static int process_access_response(struct fsnotify_group *group,
@@ -430,7 +457,7 @@ static int process_access_response(struct fsnotify_group *group,
 				   struct iov_iter *info,
 				   size_t info_len)
 {
-	struct fanotify_perm_event *event;
+	struct fanotify_perm_event *event = NULL, *pos;
 	int fd = response_struct->fd;
 	u32 response = response_struct->response;
 	int errno = fanotify_get_response_errno(response);
@@ -495,15 +522,23 @@ static int process_access_response(struct fsnotify_group *group,
 	if (fd < 0)
 		return -EINVAL;
 
-	spin_lock(&group->notification_lock);
-	list_for_each_entry(event, &group->fanotify_data.access_list,
-			    fae.fse.list) {
-		if (event->fd != fd)
-			continue;
+	if (!group->fanotify_data.access_hash)
+		return -ENOENT;
 
+	spin_lock(&group->notification_lock);
+	/*
+	 * Pick the tail-most matching entry to preserve FIFO order if
+	 * userspace closed and reused an fd before responding.
+	 */
+	hlist_for_each_entry(pos, fanotify_access_hash_bucket(group, fd),
+			     fae.merge_list) {
+		if (pos->fd == fd)
+			event = pos;
+	}
+	if (event) {
+		hlist_del_init(&event->fae.merge_list);
 		list_del_init(&event->fae.fse.list);
 		finish_permission_event(group, event, response, &friar);
-		wake_up(&group->fanotify_data.access_waitq);
 		return ret;
 	}
 	spin_unlock(&group->notification_lock);
@@ -1006,16 +1041,23 @@ static ssize_t fanotify_read(struct kiocb *iocb, struct iov_iter *to)
 		if (!fanotify_is_perm_event(event->mask)) {
 			fsnotify_destroy_event(group, &event->fse);
 		} else {
-			if (ret <= 0 || FANOTIFY_PERM(event)->fd < 0) {
+			struct fanotify_perm_event *pevent =
+				FANOTIFY_PERM(event);
+
+			if (ret <= 0 || pevent->fd < 0) {
 				spin_lock(&group->notification_lock);
-				finish_permission_event(group,
-					FANOTIFY_PERM(event), FAN_DENY, NULL);
-				wake_up(&group->fanotify_data.access_waitq);
+				finish_permission_event(group, pevent,
+							FAN_DENY, NULL);
 			} else {
+				struct hlist_head *bucket =
+					fanotify_access_hash_bucket(group,
+								    pevent->fd);
+
 				spin_lock(&group->notification_lock);
 				list_add_tail(&event->fse.list,
-					&group->fanotify_data.access_list);
-				FANOTIFY_PERM(event)->recv_pid = current->pid;
+					      &group->fanotify_data.access_list);
+				hlist_add_head(&event->merge_list, bucket);
+				pevent->recv_pid = current->pid;
 				spin_unlock(&group->notification_lock);
 			}
 		}
@@ -1086,6 +1128,7 @@ static int fanotify_release(struct inode *ignored, struct file *file)
 
 		event = list_first_entry(&group->fanotify_data.access_list,
 				struct fanotify_perm_event, fae.fse.list);
+		hlist_del_init(&event->fae.merge_list);
 		list_del_init(&event->fae.fse.list);
 		finish_permission_event(group, event, FAN_ALLOW, NULL);
 		spin_lock(&group->notification_lock);
@@ -1110,9 +1153,6 @@ static int fanotify_release(struct inode *ignored, struct file *file)
 	}
 	spin_unlock(&group->notification_lock);
 
-	/* Response for all permission events it set, wakeup waiters */
-	wake_up(&group->fanotify_data.access_waitq);
-
 	/* matches the fanotify_init->fsnotify_alloc_group */
 	fsnotify_destroy_group(group);
 
@@ -1563,6 +1603,20 @@ static struct hlist_head *fanotify_alloc_merge_hash(void)
 	return hash;
 }
 
+static struct hlist_head *fanotify_alloc_access_hash(void)
+{
+	struct hlist_head *hash;
+
+	hash = kmalloc_array(FANOTIFY_ACCESS_HTABLE_SIZE,
+			     sizeof(struct hlist_head), GFP_KERNEL_ACCOUNT);
+	if (!hash)
+		return NULL;
+
+	__hash_init(hash, FANOTIFY_ACCESS_HTABLE_SIZE);
+
+	return hash;
+}
+
 DEFINE_CLASS(fsnotify_group,
 	     struct fsnotify_group *,
 	     if (!IS_ERR_OR_NULL(_T)) fsnotify_destroy_group(_T),
@@ -1680,7 +1734,6 @@ SYSCALL_DEFINE2(fanotify_init, unsigned int, flags, unsigned int, event_f_flags)
 	if (force_o_largefile())
 		event_f_flags |= O_LARGEFILE;
 	group->fanotify_data.f_flags = event_f_flags;
-	init_waitqueue_head(&group->fanotify_data.access_waitq);
 	INIT_LIST_HEAD(&group->fanotify_data.access_list);
 	INIT_LIST_HEAD(&group->fanotify_data.perm_grp_list);
 	switch (class) {
@@ -1697,6 +1750,13 @@ SYSCALL_DEFINE2(fanotify_init, unsigned int, flags, unsigned int, event_f_flags)
 		return -EINVAL;
 	}
 
+	if (IS_ENABLED(CONFIG_FANOTIFY_ACCESS_PERMISSIONS) &&
+	    group->priority != FSNOTIFY_PRIO_NORMAL) {
+		group->fanotify_data.access_hash = fanotify_alloc_access_hash();
+		if (!group->fanotify_data.access_hash)
+			return -ENOMEM;
+	}
+
 	BUILD_BUG_ON(!(FANOTIFY_ADMIN_INIT_FLAGS & FAN_UNLIMITED_QUEUE));
 	if (flags & FAN_UNLIMITED_QUEUE) {
 		group->max_events = UINT_MAX;
diff --git a/include/linux/fsnotify_backend.h b/include/linux/fsnotify_backend.h
index 329c64ea3..38f08dc32 100644
--- a/include/linux/fsnotify_backend.h
+++ b/include/linux/fsnotify_backend.h
@@ -266,9 +266,10 @@ struct fsnotify_group {
 		struct fanotify_group_private_data {
 			/* Hash table of events for merge */
 			struct hlist_head *merge_hash;
+			/* Hash table of pending permission events by fd */
+			struct hlist_head *access_hash;
 			/* allows a group to block waiting for a userspace response */
 			struct list_head access_list;
-			wait_queue_head_t access_waitq;
 			int flags;           /* flags from fanotify_init() */
 			int f_flags; /* event_f_flags from fanotify_init() */
 			struct ucounts *ucounts;

---
base-commit: 4282ca8931bb8199f569bb2bb46752b22b6b31f4
change-id: 20270101-fanotify-perm-scale-4a18f537c912

Best regards,
-- 
Fedor Truntsev <ftruncev@gmail.com>

