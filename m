From: Xiubo Li <xiubo.li@clyso.com>
Date: Fri, 25 Dec 2026 12:55:27 +0100
Subject: [PATCH 01/11] cachefiles: track the size of writes by
 fscache_write_to_cache()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-cachefiles-state-v1-1-583240f65562@clyso.com>
References: <20261225-cachefiles-state-v1-0-583240f65562@clyso.com>
In-Reply-To: <20261225-cachefiles-state-v1-0-583240f65562@clyso.com>
To: David Howells <dhowells@redhat.com>, Paulo Alcantara <pc@manguebit.org>, 
 "Christian Brauner (Amutable)" <brauner@kernel.org>
Cc: netfs@lists.linux.dev, linux-fsdevel@vger.kernel.org, 
 ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798199734; l=11231;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=11z48u4QgDypNNlevZtDh79ydXD23kdWOKqaTGF5Hno=;
 b=2s0Ne+Riz+rGyWoBrNxQMIz83Z+6L/maXy3dInzwScEqUBcM+CDl9pwMKVSM3pAAAyVqkqKvZ
 XD8paE7yiODB82Iwzd4noqFBVZgkOC+9+JtSgHWeT3r9lF7akUXvf1f
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On a ceph mount with "fsc", a read can return zeros instead of the
file's data.  It needs plain buffered I/O only:

  - read a file of 102943 bytes that isn't cached yet
  - append 100k, fsync(), drop the page cache
  - ftruncate() to 2M, read 64k at 1M, drop the page cache
  - read 50k at 102943: zeros

ceph copies what it writes to the cache with fscache_write_to_cache().
Unlike the writes issued by netfslib, these don't get to
cachefiles_collect_write(), so object->object_size stays at 102943 when
the append extends the backing file.  The read at 1M does get there.
It is beyond the end of the backing file, and what the file has after
object_size is taken for the padding of the tail block and cleared.  The
cachefiles_trunc tracepoint shows the 100k going away:

  CLRPAD l=1921f->33000

Such a write can also leave a hole in the backing file, but content_info
remains CACHEFILES_CONTENT_ALL.

Do the accounting when the write is prepared, before it is issued: move
object_size past the new data and switch to CACHEFILES_CONTENT_BACKFS_MAP.
Remember in the object that there were such writes, so that
cachefiles_collect_write(), which works with sizes sampled when its
request was started, neither goes back to CACHEFILES_CONTENT_ALL nor
lowers object_size.

A mutex serialises this with cachefiles_collect_write() and with
resizing.  Without it an append can come between reading object_size and
clearing the padding, and is lost from the cache too: with a delay added
there, the data read back is zeros without the mutex and correct with it.
Writeback takes it with folios under writeback, and the folios that a
request copied may not be unlocked yet when it is collected, so don't let
reclaim wait for these while the mutex is held.  When reclaim was simulated
at that point, 6 of 6 collections hung without this and none with it.

The netfs has to pass zeros after the EOF, as padding that gets jumped over
isn't cleared for these writes.  ceph, the only user, does that with "ceph:
clear the page after the EOF before writing it back", sent separately.

Only objects written by fscache_write_to_cache(), that is ceph's, go back
to SEEK_DATA/SEEK_HOLE.  Rereading a cached 16M file showed no difference
beyond the noise (medians of 3 rounds: 0.200s, 0.197s and 0.191s before,
0.207s, 0.191s and 0.199s after).

Tested with ceph on a KASAN and lockdep kernel, cache on ext4, before and
after this series:

                                        before        after
  growing files, files with bad reads   133 of 1998   0 of 3000
  random I/O with truncates, runs
    reading wrong data                  2 of 84       0 of 84
    failing with ENODATA or SIGBUS      31 of 84      0 of 84

The first test appends to, extends and reads files that were read into
the cache before.

Fixes: c990057233d1 ("cachefiles: Don't rely on backing fs storage map for most use cases")
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/cachefiles/interface.c | 18 +++++++++++++--
 fs/cachefiles/internal.h  |  2 ++
 fs/cachefiles/io.c        | 56 ++++++++++++++++++++++++++++++++++++++++++-----
 3 files changed, 68 insertions(+), 8 deletions(-)

diff --git a/fs/cachefiles/interface.c b/fs/cachefiles/interface.c
index af12236d4700..0fbf305bd1dd 100644
--- a/fs/cachefiles/interface.c
+++ b/fs/cachefiles/interface.c
@@ -7,6 +7,7 @@
 
 #include <linux/slab.h>
 #include <linux/mount.h>
+#include <linux/sched/mm.h>
 #include <linux/xattr.h>
 #include <linux/file.h>
 #include <linux/namei.h>
@@ -35,6 +36,7 @@ struct cachefiles_object *cachefiles_alloc_object(struct fscache_cookie *cookie)
 	refcount_set(&object->ref, 1);
 
 	spin_lock_init(&object->lock);
+	mutex_init(&object->size_lock);
 	INIT_LIST_HEAD(&object->cache_link);
 	object->volume = volume;
 	object->debug_id = atomic_inc_return(&cachefiles_object_debug_id);
@@ -211,10 +213,19 @@ static void cachefiles_resize_cookie(struct netfs_cache_resources *cres,
 	struct fscache_cookie *cookie = object->cookie;
 	const struct cred *saved_cred;
 	struct file *file = cachefiles_cres_file(cres);
-	uoff_t i_size = i_size_read(file_inode(file));
+	unsigned int nofs_flags;
+	uoff_t i_size;
 
 	_enter("%llu->%llu", object->object_size, new_size);
 
+	/* Writeback takes the mutex with folios under writeback, so reclaim must
+	 * not wait for these.
+	 */
+	nofs_flags = memalloc_nofs_save();
+	mutex_lock(&object->size_lock);
+
+	i_size = i_size_read(file_inode(file));
+
 	/* If the file shrank, we need to downsize the backing file and clear
 	 * the end of the final block.
 	 */
@@ -227,7 +238,7 @@ static void cachefiles_resize_cookie(struct netfs_cache_resources *cres,
 		object->cookie->object_size = new_size;
 		if (new_size == 0)
 			object->content_info = CACHEFILES_CONTENT_NO_DATA;
-		return;
+		goto out_unlock;
 	}
 
 	/* The file is being expanded.  We don't need to do anything
@@ -237,6 +248,9 @@ static void cachefiles_resize_cookie(struct netfs_cache_resources *cres,
 out:
 	object->object_size = new_size;
 	cookie->object_size = new_size;
+out_unlock:
+	mutex_unlock(&object->size_lock);
+	memalloc_nofs_restore(nofs_flags);
 }
 
 /*
diff --git a/fs/cachefiles/internal.h b/fs/cachefiles/internal.h
index 664be64ab538..3ad20b26f022 100644
--- a/fs/cachefiles/internal.h
+++ b/fs/cachefiles/internal.h
@@ -51,6 +51,7 @@ struct cachefiles_object {
 	char				*d_name;	/* Backing file name */
 	unsigned long			flags;
 #define CACHEFILES_OBJECT_USING_TMPFILE	0		/* Have an unlinked tmpfile */
+#define CACHEFILES_OBJECT_UNCOLLECTED	1		/* Written by fscache_write_to_cache() */
 	uoff_t				object_size;	/* Size of the object stored
 							 * (independent of cookie->object_size for
 							 * coherency reasons)
@@ -58,6 +59,7 @@ struct cachefiles_object {
 	atomic64_t			read_limit;	/* Point beyond which uncommitted writes */
 	int				debug_id;
 	spinlock_t			lock;
+	struct mutex			size_lock;	/* Serialises updates of object_size */
 	refcount_t			ref;
 	enum cachefiles_content		content_info;	/* Info about content presence */
 };
diff --git a/fs/cachefiles/io.c b/fs/cachefiles/io.c
index e1d0f38f1c18..6e3aae6645cc 100644
--- a/fs/cachefiles/io.c
+++ b/fs/cachefiles/io.c
@@ -491,6 +491,30 @@ int __cachefiles_prepare_write(struct cachefiles_object *object,
 	return ret;
 }
 
+/*
+ * Note that fscache_write_to_cache() is about to write to the backing file.
+ *
+ * These writes don't go through cachefiles_collect_write(), so do the accounting
+ * here, before the write is issued: move object_size past the new data so that
+ * it isn't taken for padding and cleared, and stop assuming that the backing
+ * file has no holes, as the write may be discontiguous.
+ *
+ * Padding that gets jumped over isn't cleared: the netfs has to pass zeros
+ * after the EOF.
+ */
+static void cachefiles_note_uncollected_write(struct cachefiles_object *object,
+					      uoff_t end, uoff_t i_size)
+{
+	mutex_lock(&object->size_lock);
+	set_bit(CACHEFILES_OBJECT_UNCOLLECTED, &object->flags);
+	object->content_info = CACHEFILES_CONTENT_BACKFS_MAP;
+	object->object_size = umax(object->object_size, umin(end, i_size));
+	mutex_unlock(&object->size_lock);
+}
+
+/*
+ * Prepare for a write by fscache_write_to_cache().
+ */
 static int cachefiles_prepare_write(struct netfs_cache_resources *cres,
 				    uoff_t *_start, size_t *_len, size_t upper_len,
 				    uoff_t i_size, bool no_space_allocated_yet)
@@ -512,6 +536,8 @@ static int cachefiles_prepare_write(struct netfs_cache_resources *cres,
 					 _start, _len, upper_len,
 					 no_space_allocated_yet);
 	cachefiles_end_secure(cache, saved_cred);
+	if (ret == 0)
+		cachefiles_note_uncollected_write(object, *_start + *_len, i_size);
 	return ret;
 }
 
@@ -633,7 +659,8 @@ static void cachefiles_issue_write(struct netfs_io_subrequest *subreq)
  * Concurrent updates should be protected against by the caller.  Netfslib
  * holds NETFS_ICTX_WB_LOCK as a lock on writeback requests.  DIO writes
  * invalidate the cookie and caching is kept disabled until all users have
- * unused the cookie.
+ * unused the cookie.  Writes by fscache_write_to_cache() aren't covered by
+ * that; object->size_lock serialises us with those and with resizing.
  */
 static void cachefiles_collect_write(struct netfs_io_request *wreq,
 				     uoff_t start, size_t len,
@@ -647,14 +674,24 @@ static void cachefiles_collect_write(struct netfs_io_request *wreq,
 	uoff_t read_limit;
 	uoff_t old_size = cres->cache_i_size;
 	uoff_t new_size;
-	uoff_t data_to = object->object_size;
+	uoff_t data_to;
+	bool uncollected;
 	uoff_t end = start + len;
 	uoff_t pad_end;
+	unsigned int nofs_flags;
 	int ret;
 
 	if (!file)
 		return;
 
+	/* The folios that were copied may not be unlocked yet, so reclaim must
+	 * not wait for these.
+	 */
+	nofs_flags = memalloc_nofs_save();
+	mutex_lock(&object->size_lock);
+
+	data_to = object->object_size;
+	uncollected = test_bit(CACHEFILES_OBJECT_UNCOLLECTED, &object->flags);
 	inode = file_inode(file);
 	new_size = i_size_read(inode);
 
@@ -667,7 +704,7 @@ static void cachefiles_collect_write(struct netfs_io_request *wreq,
 		trace_cachefiles_io_error(object, inode, -EIO,
 					  cachefiles_trace_alignment_error);
 		cachefiles_remove_object_xattr(cache, object, file->f_path.dentry);
-		return;
+		goto out_unlock;
 	}
 
 	/* If this is recording a gap, due to discontiguous writes or lack of
@@ -695,7 +732,7 @@ static void cachefiles_collect_write(struct netfs_io_request *wreq,
 							  cachefiles_trace_trunc_error);
 				cachefiles_io_error_obj(object, "truncate failed %d", ret);
 				cachefiles_remove_object_xattr(cache, object, file->f_path.dentry);
-				return;
+				goto out_unlock;
 			}
 
 			object->content_info = CACHEFILES_CONTENT_NO_DATA;
@@ -709,7 +746,7 @@ static void cachefiles_collect_write(struct netfs_io_request *wreq,
 
 	/* First case: The backing file was empty. */
 	if (old_size == 0) {
-		if (start == 0)
+		if (start == 0 && !uncollected)
 			object->content_info = CACHEFILES_CONTENT_ALL;
 		else
 			object->content_info = CACHEFILES_CONTENT_BACKFS_MAP;
@@ -788,7 +825,7 @@ static void cachefiles_collect_write(struct netfs_io_request *wreq,
 						  cachefiles_trace_fallocate_error);
 			cachefiles_io_error_obj(object, "fallocate zero pad failed %d", ret);
 			cachefiles_remove_object_xattr(cache, object, file->f_path.dentry);
-			return;
+			goto out_unlock;
 		}
 	}
 
@@ -804,9 +841,16 @@ static void cachefiles_collect_write(struct netfs_io_request *wreq,
 	 */
 	object->object_size = umin(read_limit, wreq->i_size);
 
+	/* wreq->i_size and old_size may predate an uncollected write. */
+	if (uncollected)
+		object->object_size = umax(object->object_size, data_to);
+
 	/* Raise the limit at which reads can access the file. */
 	/* Update read_limit after content_info */
 	atomic64_set_release(&object->read_limit, read_limit);
+out_unlock:
+	mutex_unlock(&object->size_lock);
+	memalloc_nofs_restore(nofs_flags);
 }
 
 /*

-- 
2.53.0

