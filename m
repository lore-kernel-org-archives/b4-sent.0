From: Xiubo Li <xiubo.li@clyso.com>
Date: Fri, 25 Dec 2026 12:55:35 +0100
Subject: [PATCH 09/11] cachefiles: drop the old file if an invalidation
 fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-cachefiles-state-v1-9-583240f65562@clyso.com>
References: <20261225-cachefiles-state-v1-0-583240f65562@clyso.com>
In-Reply-To: <20261225-cachefiles-state-v1-0-583240f65562@clyso.com>
To: David Howells <dhowells@redhat.com>, Paulo Alcantara <pc@manguebit.org>, 
 "Christian Brauner (Amutable)" <brauner@kernel.org>
Cc: netfs@lists.linux.dev, linux-fsdevel@vger.kernel.org, 
 ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798199734; l=2683;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=DM6BYGe2fPzi1BsLIn4UnaDb6vpjNX5VVgh6VWKOfnM=;
 b=6OryS/dCq8gam7qjgKVHipxWq1rzmB19i6LVf7RP2KhMdoW1r0MBPWKWtSkzytgQLkG6/IXcn
 wUuT6SdcOXXAp9He7dDlVEilN0xkX6J7AJbcS6YIDXTpV/J63LHn1YY
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

cachefiles_invalidate_cookie() replaces the backing file with a new one.
If that can't be created, for example because the cache has no space, the
object keeps the old file.  fscache doesn't use it any more, but when the
object is withdrawn, cachefiles_commit_object() still updates the xattr of
that file.  The cookie has the state of the new data by then, so the old
data becomes valid.

On ceph, this happens if the file is still open when cachefilesd is
restarted.  Without the restart, the version of the file has changed again
until the xattr is checked.

Mark such an object, and delete its file when it is withdrawn.

With the creation of the file made to fail, on a KASAN and lockdep kernel,
files with old data after another client wrote to them and cachefilesd was
restarted: 12 of 18 before, 0 of 18 with this series.

Fixes: 1f08c925e7a3 ("cachefiles: Implement backing file wrangling")
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/cachefiles/interface.c | 5 ++++-
 fs/cachefiles/internal.h  | 1 +
 2 files changed, 5 insertions(+), 1 deletion(-)

diff --git a/fs/cachefiles/interface.c b/fs/cachefiles/interface.c
index 5e291f845d89..49429cc324d3 100644
--- a/fs/cachefiles/interface.c
+++ b/fs/cachefiles/interface.c
@@ -289,7 +289,8 @@ static void cachefiles_clean_up_object(struct cachefiles_object *object,
 {
 	struct file *file;
 
-	if (test_bit(FSCACHE_COOKIE_RETIRED, &object->cookie->flags)) {
+	if (test_bit(FSCACHE_COOKIE_RETIRED, &object->cookie->flags) ||
+	    test_bit(CACHEFILES_OBJECT_STALE, &object->flags)) {
 		if (!test_bit(CACHEFILES_OBJECT_USING_TMPFILE, &object->flags)) {
 			cachefiles_see_object(object, cachefiles_obj_see_clean_delete);
 			_debug("- inval object OBJ%x", object->debug_id);
@@ -409,6 +410,8 @@ static bool cachefiles_invalidate_cookie(struct fscache_cookie *cookie)
 	return true;
 
 failed:
+	/* Don't commit the old file with the state of the new data. */
+	set_bit(CACHEFILES_OBJECT_STALE, &object->flags);
 	_leave(" = f");
 	return false;
 }
diff --git a/fs/cachefiles/internal.h b/fs/cachefiles/internal.h
index 3ad20b26f022..de94595b0a09 100644
--- a/fs/cachefiles/internal.h
+++ b/fs/cachefiles/internal.h
@@ -52,6 +52,7 @@ struct cachefiles_object {
 	unsigned long			flags;
 #define CACHEFILES_OBJECT_USING_TMPFILE	0		/* Have an unlinked tmpfile */
 #define CACHEFILES_OBJECT_UNCOLLECTED	1		/* Written by fscache_write_to_cache() */
+#define CACHEFILES_OBJECT_STALE		2		/* Failed to invalidate */
 	uoff_t				object_size;	/* Size of the object stored
 							 * (independent of cookie->object_size for
 							 * coherency reasons)

-- 
2.53.0

