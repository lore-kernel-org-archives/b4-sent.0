From: yuting liu <2509741240@qq.com>
Date: Wed, 23 Dec 2026 03:14:08 +0000
Subject: [PATCH v2] locks: skip the blocked list walk when no conflict is
 possible
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-lockq-v2-1-dd084df08f4f@qq.com>
X-B4-Tracking: v=1; b=H4sIAH88K2sC/zWNyw6CMBBFf4XM2hqmGERX/odhQetUxge1LTYa0
 n+Xoi5Pcu65EwTyTAH2xQSeIge2wwxyVYDuu+FMgk8zgyxljVKW4mb11YkGFVa1IdORhtl9eDL
 8WjrH9svhqS6kxzzORs9htP69HEXM3r+Jv2ZEgWKLWuFOVUjN5uDcWts7tCmlD+F0NPGpAAAA
X-Change-ID: 20261220-lockq-81b136fefaec
To: viro@zeniv.linux.org.uk, cel@kernel.org, brauner@kernel.org, 
 alex.aring@gmail.com, jack@suse.cz, jlayton@kernel.org
Cc: linux-kernel@vger.kernel.org, linux-fsdevel@vger.kernel.org, 
 NeilBrown <neil@brown.name>, yuting liu <2509741240@qq.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797995647; l=8982;
 i=2509741240@qq.com; s=20261220; h=from:subject:message-id;
 bh=tNzNdZ/zRlCnWZBsV1hmTBJVh5nvUedmaXXoYX10/Fo=;
 b=WSELFjYAvMAEOJjJWF7yPyQnSO79u5Qoof2HF6/1T2PR4ACat5vHI19yGrgXlCHL3hnF70mMH
 cUO1N8iENFRAvtHf0gHaobZIxwxWDAWIcIH9c2tPBYTs5Q+VZL4GdyB
X-Developer-Key: i=2509741240@qq.com; a=ed25519;
 pk=TOp+GjtaDk2Y9UhlGweNV+/YgF4nwjd0NJyI74uYls0=
X-Endpoint-Received: by B4 Relay for 2509741240@qq.com/20261220 with auth_id=1940
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

__locks_insert_block() walks the blocked list of a lock to find the first
request on it that conflicts with the new waiter, and queues the new
waiter behind that request. Requests that do not conflict with each
other all end up on the same list, so the walk gets longer with every
one of them: when N such requests wait for the same lock, the i-th of
them walks i-1 entries, N^2/2 conflict checks in total, all under the
global blocked_lock_lock.

This is what happens when the threads of one process wait for a POSIX
lock held by another process, since locks of the same owner do not
conflict, and when readers wait for a writer to give up its lock, no
matter who owns the read requests.

Keep a summary of each blocked list in the lock that owns it, in two
bits of a new ->flc_blocked_flags field: whether a write lock was
requested and whether requests of different owners were queued. Both
are only ever set and are cleared when the list becomes empty, so they
are cheap to maintain and can only be stale in a way that causes a walk
that was not needed. A new waiter that asks for a read lock while no
write lock was requested, or that owns every request on the list,
cannot conflict with anything on it and is appended without a walk.

A waiter that may conflict is queued exactly as before, so the
resulting queue is the same in every case. Chains of conflicting
requests, where each list holds a single entry, gain nothing from this.

Measured in a QEMU TCG guest, so only the comparison within a column
is meaningful. N threads of one process block in F_SETLKW on a range
locked by another process; the table gives the time from the first
pthread_create() until all of them sleep on the lock (two runs, median
of 3 repetitions each, averaged):

			before		after		pipe instead of the lock
	N =  6400		 1.44 s		 1.27 s		 1.22 s
	N = 12800		 4.41 s		 2.65 s		 2.74 s
	N = 25600		15.7 s		 5.18 s		 4.79 s

system time:

	N =  6400		 3.17 s		 2.23 s		 2.18 s
	N = 12800		 9.04 s		 4.92 s		 4.77 s
	N = 25600		30.5 s		 9.72 s		 8.44 s

The last column is the same program with the threads blocking in
read() on a pipe instead of on the lock: with the patch, queueing on
the lock costs about as much as blocking on a pipe.

Tested with a program that queues POSIX, OFD and flock requests from
threads and processes behind a held lock, checking the order of the
grants, that no two conflicting locks are ever held, and that nothing
is left waiting. The queue built for a fixed insertion order is
identical before and after the patch.

Signed-off-by: yuting liu <2509741240@qq.com>
---
 fs/locks.c               | 99 ++++++++++++++++++++++++++++++++++++++++++++++++
 include/linux/filelock.h |  9 +++++
 2 files changed, 108 insertions(+)

diff --git a/fs/locks.c b/fs/locks.c
index 6e4ff7fce..f5b634c6d 100644
--- a/fs/locks.c
+++ b/fs/locks.c
@@ -465,6 +465,9 @@ static void locks_move_blocks(struct file_lock *new, struct file_lock *fl)
 	list_for_each_entry(f, &new->c.flc_blocked_requests,
 			    c.flc_blocked_member)
 		f->c.flc_blocker = &new->c;
+	/* The summary of the list moves along with it. */
+	new->c.flc_blocked_flags = fl->c.flc_blocked_flags;
+	fl->c.flc_blocked_flags = 0;
 	spin_unlock(&blocked_lock_lock);
 }
 
@@ -752,8 +755,12 @@ static void locks_delete_global_blocked(struct file_lock_core *waiter)
  */
 static void __locks_unlink_block(struct file_lock_core *waiter)
 {
+	struct file_lock_core *blocker = waiter->flc_blocker;
+
 	locks_delete_global_blocked(waiter);
 	list_del_init(&waiter->flc_blocked_member);
+	if (blocker && list_empty(&blocker->flc_blocked_requests))
+		blocker->flc_blocked_flags = 0;
 }
 
 static void __locks_wake_up_blocks(struct file_lock_core *blocker)
@@ -838,6 +845,87 @@ int locks_delete_block(struct file_lock *waiter)
 }
 EXPORT_SYMBOL(locks_delete_block);
 
+/*
+ * ->flc_blocked_flags summarises the requests on ->flc_blocked_requests while
+ * that list is not empty:
+ *
+ *   FLC_BLOCKED_WRITER  a request for a write lock was queued
+ *   FLC_BLOCKED_MIXED   requests with more than one owner were queued
+ *
+ * The flags are only ever set, and are cleared when the list becomes empty, so
+ * they may describe requests that are gone again. They are protected by
+ * blocked_lock_lock.
+ */
+
+/*
+ * Whether a conflict between @flc1 and @flc2 is ruled out because they have the
+ * same owner: POSIX and OFD locks with the same ->flc_owner never conflict,
+ * and so flock locks on the same file. This does not apply to leases.
+ */
+static bool locks_same_owner(struct file_lock_core *flc1,
+			     struct file_lock_core *flc2)
+{
+	if (flc1->flc_flags & FL_FLOCK)
+		return flc1->flc_file == flc2->flc_file;
+	if (flc1->flc_flags & (FL_POSIX | FL_OFDLCK))
+		return flc1->flc_owner == flc2->flc_owner;
+	return false;
+}
+
+/*
+ * Whether @waiter may conflict with a request on the non-empty
+ * ->flc_blocked_requests list of @blocker. False is exact, true only means
+ * that the list has to be walked.
+ *
+ * Must be called with blocked_lock_lock held.
+ */
+static bool locks_may_be_blocked(struct file_lock_core *blocker,
+				 struct file_lock_core *waiter)
+{
+	struct file_lock_core *flc;
+	unsigned char flags = blocker->flc_blocked_flags;
+
+	lockdep_assert_held(&blocked_lock_lock);
+
+	/* Two read locks never conflict. */
+	if (waiter->flc_type != F_WRLCK && !(flags & FLC_BLOCKED_WRITER))
+		return false;
+
+	if (flags & FLC_BLOCKED_MIXED)
+		return true;
+
+	/* Every request on the list has the owner of the first one. */
+	flc = list_first_entry(&blocker->flc_blocked_requests,
+			       struct file_lock_core, flc_blocked_member);
+	return !locks_same_owner(flc, waiter);
+}
+
+/*
+ * Record @waiter, which was just added to the ->flc_blocked_requests list of
+ * @blocker, in the summary of that list.
+ *
+ * Must be called with blocked_lock_lock held.
+ */
+static void locks_note_blocked(struct file_lock_core *blocker,
+			       struct file_lock_core *waiter)
+{
+	struct file_lock_core *flc;
+
+	lockdep_assert_held(&blocked_lock_lock);
+
+	if (waiter->flc_type == F_WRLCK)
+		blocker->flc_blocked_flags |= FLC_BLOCKED_WRITER;
+
+	if (blocker->flc_blocked_flags & FLC_BLOCKED_MIXED)
+		return;
+
+	/* @waiter is the only request on the list: start the summary anew. */
+	flc = list_first_entry(&blocker->flc_blocked_requests,
+			       struct file_lock_core, flc_blocked_member);
+	if (flc != waiter && !locks_same_owner(flc, waiter))
+		blocker->flc_blocked_flags |= FLC_BLOCKED_MIXED;
+}
+
 /* Insert waiter into blocker's block list.
  * We use a circular list so that processes can be easily woken up in
  * the order they blocked. The documentation doesn't require this but
@@ -862,14 +950,25 @@ static void __locks_insert_block(struct file_lock_core *blocker,
 
 	BUG_ON(!list_empty(&waiter->flc_blocked_member));
 new_blocker:
+	/*
+	 * Requests that don't conflict with each other all end up on the same
+	 * list, so walking it for each of them is quadratic once many of them
+	 * queue up behind the same lock. Walk it only when the new waiter may
+	 * conflict with something on it.
+	 */
+	if (list_empty(&blocker->flc_blocked_requests) ||
+	    !locks_may_be_blocked(blocker, waiter))
+		goto add;
 	list_for_each_entry(flc, &blocker->flc_blocked_requests, flc_blocked_member)
 		if (conflict(flc, waiter)) {
 			blocker =  flc;
 			goto new_blocker;
 		}
+add:
 	waiter->flc_blocker = blocker;
 	list_add_tail(&waiter->flc_blocked_member,
 		      &blocker->flc_blocked_requests);
+	locks_note_blocked(blocker, waiter);
 
 	if ((blocker->flc_flags & (FL_POSIX|FL_OFDLCK)) == FL_POSIX)
 		locks_insert_global_blocked(waiter);
diff --git a/include/linux/filelock.h b/include/linux/filelock.h
index e909db319..ffac9846d 100644
--- a/include/linux/filelock.h
+++ b/include/linux/filelock.h
@@ -23,6 +23,14 @@
 
 #define FL_CLOSE_POSIX (FL_POSIX | FL_CLOSE)
 
+/*
+ * Flags for file_lock_core::flc_blocked_flags, a summary of the requests on
+ * ->flc_blocked_requests that lets locks.c skip walking that list when a new
+ * waiter cannot conflict with any of them.
+ */
+#define FLC_BLOCKED_WRITER	BIT(0)	/* a write lock was requested */
+#define FLC_BLOCKED_MIXED	BIT(1)	/* requests of several owners */
+
 /*
  * Special return value from posix_lock_file() and vfs_lock_file() for
  * asynchronous locking.
@@ -117,6 +125,7 @@ struct file_lock_core {
 	fl_owner_t flc_owner;
 	unsigned int flc_flags;
 	unsigned char flc_type;
+	unsigned char flc_blocked_flags;	/* FLC_BLOCKED_* */
 	pid_t flc_pid;
 	int flc_link_cpu;		/* what cpu's list is this on? */
 	wait_queue_head_t flc_wait;

---
base-commit: 741be8d29b7ed4f9410ff8e70589e93b816f150a
change-id: 20261220-lockq-81b136fefaec

Best regards,
--  
yuting liu <2509741240@qq.com>

