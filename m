From: Xiubo Li <xiubo.li@clyso.com>
Date: Fri, 25 Dec 2026 12:55:32 +0100
Subject: [PATCH 06/11] cachefiles: record on disk that the backing file got
 a hole
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-cachefiles-state-v1-6-583240f65562@clyso.com>
References: <20261225-cachefiles-state-v1-0-583240f65562@clyso.com>
In-Reply-To: <20261225-cachefiles-state-v1-0-583240f65562@clyso.com>
To: David Howells <dhowells@redhat.com>, Paulo Alcantara <pc@manguebit.org>, 
 "Christian Brauner (Amutable)" <brauner@kernel.org>
Cc: netfs@lists.linux.dev, linux-fsdevel@vger.kernel.org, 
 ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798199734; l=4782;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=Jxj0sUoYdtCIq17EKBYmf9v5gFk8IL8W58hUcgD2FwY=;
 b=FQsjouDif7r80+WcKmGQNHtatFOvdo40hAnPSthCfRben4HxUbJBB9YLGK0sS6ZmnALVI2I3l
 QszwTwhGcF2Bw5FIg1GeKmy0ttwgo1pxKgZRrbFH4G6F1xYS2kwp7lw
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If a file is only open for reading, the xattr of the object isn't updated
when copying read data leaves a hole in the backing file.  The xattr still
says CACHEFILES_CONTENT_ALL, and when the object is used again after a
remount, the hole is read as zeros:

  - read 64k at 0, umount, mount
  - read 64k at 1M, umount, mount
  - read 64k at 512k: zeros

Write the xattr when content_info changes to CACHEFILES_CONTENT_BACKFS_MAP.
Don't leave that to the time when the object is dropped, which doesn't come
if the machine crashes.  It isn't needed for a file that has no name yet or
that is in use for writing: the former gets its xattr when it is linked,
and the latter is marked dirty on disk.  Take the mutex for marking it, so
that this can't replace the marker.

A crash right between writing the data and the xattr still leaves the wrong
state behind.

Files with zeros, on ceph with the cache on ext4:

                                before    after
  umount before the last read   6 of 6    0 of 6
  crash before the last read    8 of 8    0 of 8

Fixes: c990057233d1 ("cachefiles: Don't rely on backing fs storage map for most use cases")
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/cachefiles/io.c    | 26 ++++++++++++++++++++++++++
 fs/cachefiles/xattr.c |  7 +++++++
 2 files changed, 33 insertions(+)

diff --git a/fs/cachefiles/io.c b/fs/cachefiles/io.c
index c20846da39f7..f96e5e6e04e2 100644
--- a/fs/cachefiles/io.c
+++ b/fs/cachefiles/io.c
@@ -640,6 +640,26 @@ static void cachefiles_issue_write(struct netfs_io_subrequest *subreq)
 			 netfs_write_subrequest_terminated, subreq);
 }
 
+/*
+ * Record on disk that the backing file has got a hole.  If the cookie is in use
+ * for writing, the object is marked dirty and gets committed later on, but data
+ * that was read is cached without that.
+ */
+static void cachefiles_note_hole(struct cachefiles_object *object)
+{
+	struct cachefiles_cache *cache = object->volume->cache;
+	const struct cred *saved_cred;
+
+	if (test_bit(CACHEFILES_OBJECT_USING_TMPFILE, &object->flags) ||
+	    test_bit(FSCACHE_COOKIE_LOCAL_WRITE, &object->cookie->flags))
+		return;
+
+	cachefiles_begin_secure(cache, &saved_cred);
+	if (cachefiles_set_object_xattr(object) < 0)
+		set_bit(FSCACHE_COOKIE_NEEDS_UPDATE, &object->cookie->flags);
+	cachefiles_end_secure(cache, saved_cred);
+}
+
 /*
  * Collect the result of buffered writeback to the cache.  This includes
  * copying a read to the cache.  Netfslib collates the results, which might
@@ -685,6 +705,7 @@ static void cachefiles_collect_write(struct netfs_io_request *wreq,
 	uoff_t end = start + len;
 	uoff_t pad_end;
 	bool copy = wreq->origin == NETFS_PGPRIV2_COPY_TO_CACHE;
+	enum cachefiles_content old_content;
 	unsigned int nofs_flags;
 	int ret;
 
@@ -701,6 +722,7 @@ static void cachefiles_collect_write(struct netfs_io_request *wreq,
 	if (file != READ_ONCE(object->file))
 		goto out_unlock;
 
+	old_content = object->content_info;
 	data_to = object->object_size;
 	uncollected = test_bit(CACHEFILES_OBJECT_UNCOLLECTED, &object->flags);
 	inode = file_inode(file);
@@ -870,6 +892,10 @@ static void cachefiles_collect_write(struct netfs_io_request *wreq,
 	if (uncollected || copy)
 		object->object_size = umax(object->object_size, data_to);
 
+	if (object->content_info != old_content &&
+	    object->content_info == CACHEFILES_CONTENT_BACKFS_MAP)
+		cachefiles_note_hole(object);
+
 	/* Raise the limit at which reads can access the file. */
 	/* Update read_limit after content_info */
 	atomic64_set_release(&object->read_limit, read_limit);
diff --git a/fs/cachefiles/xattr.c b/fs/cachefiles/xattr.c
index 068e2c14e894..ccc84d91b96a 100644
--- a/fs/cachefiles/xattr.c
+++ b/fs/cachefiles/xattr.c
@@ -13,6 +13,7 @@
 #include <linux/quotaops.h>
 #include <linux/xattr.h>
 #include <linux/slab.h>
+#include <linux/sched/mm.h>
 #include <linux/unaligned.h>
 #include "internal.h"
 
@@ -264,14 +265,20 @@ void cachefiles_prepare_to_write(struct fscache_cookie *cookie)
 	const struct cred *saved_cred;
 	struct cachefiles_object *object = cookie->cache_priv;
 	struct cachefiles_cache *cache = object->volume->cache;
+	unsigned int nofs_flags;
 
 	_enter("c=%08x", object->cookie->debug_id);
 
+	/* Don't let cachefiles_note_hole() replace the marker. */
+	nofs_flags = memalloc_nofs_save();
+	mutex_lock(&object->size_lock);
 	if (!test_bit(CACHEFILES_OBJECT_USING_TMPFILE, &object->flags)) {
 		cachefiles_begin_secure(cache, &saved_cred);
 		cachefiles_set_object_xattr(object);
 		cachefiles_end_secure(cache, saved_cred);
 	}
+	mutex_unlock(&object->size_lock);
+	memalloc_nofs_restore(nofs_flags);
 }
 
 /*

-- 
2.53.0

