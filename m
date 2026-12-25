From: Xiubo Li <xiubo.li@clyso.com>
Date: Fri, 25 Dec 2026 12:55:29 +0100
Subject: [PATCH 03/11] cachefiles: reset the state of an object when it is
 invalidated
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-cachefiles-state-v1-3-583240f65562@clyso.com>
References: <20261225-cachefiles-state-v1-0-583240f65562@clyso.com>
In-Reply-To: <20261225-cachefiles-state-v1-0-583240f65562@clyso.com>
To: David Howells <dhowells@redhat.com>, Paulo Alcantara <pc@manguebit.org>, 
 "Christian Brauner (Amutable)" <brauner@kernel.org>
Cc: netfs@lists.linux.dev, linux-fsdevel@vger.kernel.org, 
 ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798199734; l=5044;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=dJBwhmzGaBhYhM9GWOh3SUgFFbfk7sDkLipDj1gCu1o=;
 b=3T35iLHUu3q3OSe41IwjHGOImPMsCGN4+hpkkEMFvXfCs1kI84Ljhtp2nB7jFv5EeU5WDSwcF
 lh8SsXlrXsTBZSaP2Ar6bG9nhs6XJRAHL4MGcBYjYchDngd7MHpwsiN
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

An invalidation gives the object a new, empty backing file, but
object_size, read_limit and CACHEFILES_OBJECT_UNCOLLECTED keep describing
the old one.  Requests that were started before also go on with the old
file, and when they are collected, their data is accounted to the new
file, which doesn't have it.

Reset the state under size_lock when the file is replaced, and ignore
collection, legacy writes and resizing for a file that is no longer that
of the object.

Also don't let cachefiles_create_tmpfile() set content_info.  That claimed
CACHEFILES_CONTENT_ALL for the old file, even if no new one could be
created.  Set it when a new object gets its file.

Tested together with the next patch, see there.

Fixes: c990057233d1 ("cachefiles: Don't rely on backing fs storage map for most use cases")
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/cachefiles/interface.c | 11 +++++++++++
 fs/cachefiles/io.c        | 17 +++++++++++++----
 fs/cachefiles/namei.c     |  2 +-
 3 files changed, 25 insertions(+), 5 deletions(-)

diff --git a/fs/cachefiles/interface.c b/fs/cachefiles/interface.c
index 6013047001c2..5e291f845d89 100644
--- a/fs/cachefiles/interface.c
+++ b/fs/cachefiles/interface.c
@@ -227,6 +227,12 @@ static void cachefiles_resize_cookie(struct netfs_cache_resources *cres,
 	nofs_flags = memalloc_nofs_save();
 	mutex_lock(&object->size_lock);
 
+	/* The file was replaced by an invalidation: it has no old data. */
+	if (file != READ_ONCE(object->file)) {
+		cookie->object_size = new_size;
+		goto out_unlock;
+	}
+
 	i_size = i_size_read(file_inode(file));
 
 	/* If the file shrank, we need to downsize the backing file and clear
@@ -362,15 +368,20 @@ static bool cachefiles_invalidate_cookie(struct fscache_cookie *cookie)
 
 	/* Substitute the VFS target */
 	_debug("sub");
+	mutex_lock(&object->size_lock);
 	spin_lock(&object->lock);
 
 	old_file = object->file;
 	object->file = new_file;
+	object->object_size = 0;
+	atomic64_set(&object->read_limit, 0);
 	object->content_info = CACHEFILES_CONTENT_NO_DATA;
+	clear_bit(CACHEFILES_OBJECT_UNCOLLECTED, &object->flags);
 	set_bit(CACHEFILES_OBJECT_USING_TMPFILE, &object->flags);
 	set_bit(FSCACHE_COOKIE_NEEDS_UPDATE, &object->cookie->flags);
 
 	spin_unlock(&object->lock);
+	mutex_unlock(&object->size_lock);
 	_debug("subbed");
 
 	/* Allow I/O to take place again */
diff --git a/fs/cachefiles/io.c b/fs/cachefiles/io.c
index 6e3aae6645cc..a8c93d59ece2 100644
--- a/fs/cachefiles/io.c
+++ b/fs/cachefiles/io.c
@@ -503,12 +503,16 @@ int __cachefiles_prepare_write(struct cachefiles_object *object,
  * after the EOF.
  */
 static void cachefiles_note_uncollected_write(struct cachefiles_object *object,
+					      struct file *file,
 					      uoff_t end, uoff_t i_size)
 {
 	mutex_lock(&object->size_lock);
-	set_bit(CACHEFILES_OBJECT_UNCOLLECTED, &object->flags);
-	object->content_info = CACHEFILES_CONTENT_BACKFS_MAP;
-	object->object_size = umax(object->object_size, umin(end, i_size));
+	/* Nothing to note if an invalidation has replaced the file. */
+	if (file == READ_ONCE(object->file)) {
+		set_bit(CACHEFILES_OBJECT_UNCOLLECTED, &object->flags);
+		object->content_info = CACHEFILES_CONTENT_BACKFS_MAP;
+		object->object_size = umax(object->object_size, umin(end, i_size));
+	}
 	mutex_unlock(&object->size_lock);
 }
 
@@ -537,7 +541,8 @@ static int cachefiles_prepare_write(struct netfs_cache_resources *cres,
 					 no_space_allocated_yet);
 	cachefiles_end_secure(cache, saved_cred);
 	if (ret == 0)
-		cachefiles_note_uncollected_write(object, *_start + *_len, i_size);
+		cachefiles_note_uncollected_write(object, cachefiles_cres_file(cres),
+						  *_start + *_len, i_size);
 	return ret;
 }
 
@@ -690,6 +695,10 @@ static void cachefiles_collect_write(struct netfs_io_request *wreq,
 	nofs_flags = memalloc_nofs_save();
 	mutex_lock(&object->size_lock);
 
+	/* What went to a file that was replaced by an invalidation is lost. */
+	if (file != READ_ONCE(object->file))
+		goto out_unlock;
+
 	data_to = object->object_size;
 	uncollected = test_bit(CACHEFILES_OBJECT_UNCOLLECTED, &object->flags);
 	inode = file_inode(file);
diff --git a/fs/cachefiles/namei.c b/fs/cachefiles/namei.c
index 9acb97692056..be63db390811 100644
--- a/fs/cachefiles/namei.c
+++ b/fs/cachefiles/namei.c
@@ -473,7 +473,6 @@ struct file *cachefiles_create_tmpfile(struct cachefiles_object *object)
 		goto err_unuse;
 out:
 	cachefiles_end_secure(cache, saved_cred);
-	object->content_info = CACHEFILES_CONTENT_ALL;
 	return file;
 
 err_unuse:
@@ -507,6 +506,7 @@ static bool cachefiles_create_file(struct cachefiles_object *object)
 	set_bit(FSCACHE_COOKIE_NEEDS_UPDATE, &object->cookie->flags);
 	set_bit(CACHEFILES_OBJECT_USING_TMPFILE, &object->flags);
 	_debug("create -> %pD{ino=%llu}", file, file_inode(file)->i_ino);
+	object->content_info = CACHEFILES_CONTENT_ALL;
 	object->file = file;
 	return true;
 }

-- 
2.53.0

