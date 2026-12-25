From: Xiubo Li <xiubo.li@clyso.com>
Date: Fri, 25 Dec 2026 12:55:30 +0100
Subject: [PATCH 04/11] cachefiles: fix the accounting of parallel copies of
 read data
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-cachefiles-state-v1-4-583240f65562@clyso.com>
References: <20261225-cachefiles-state-v1-0-583240f65562@clyso.com>
In-Reply-To: <20261225-cachefiles-state-v1-0-583240f65562@clyso.com>
To: David Howells <dhowells@redhat.com>, Paulo Alcantara <pc@manguebit.org>, 
 "Christian Brauner (Amutable)" <brauner@kernel.org>
Cc: netfs@lists.linux.dev, linux-fsdevel@vger.kernel.org, 
 ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798199734; l=4219;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=Q0Qz2Qfiz5PMb5sbsGfFddWfEymbWgpIQs1yRBfu1VM=;
 b=m+datDb7vTKRVLMISephxryg6FBce0HRvIaO9rxYMru7aeU086zpREiB6Vf89tm258IoXVw2/
 h/QDJcuVTfwAOG4Ga8ngAriE5nMPBAXDPnDzc8Zgr/n2qji8u1Ge4J5
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Requests that copy read data to the cache (NETFS_PGPRIV2_COPY_TO_CACHE,
used by ceph and nfs) aren't serialised by NETFS_ICTX_WB_LOCK.  Each works
with the size that the backing file had when it was started, so with two of
them for an empty file, both find it empty:

  - A copies 1M-1M+64k, B copies 0-64k, both see a size of 0
  - A is collected: CACHEFILES_CONTENT_BACKFS_MAP
  - B is collected, starts at 0: CACHEFILES_CONTENT_ALL
  - C copies 64k-128k, sees a size of 1M+64k and sets read_limit to it

Now everything up to 1M+64k is taken for cached, and reading at 512k
returns zeros.

The size may also be out of date because the file was truncated, and then
read_limit is raised beyond the EOF again.

For these requests, go by what was collected so far, which is read_limit,
under size_lock.  Leave out what is beyond the end of the backing file by
now, and don't lower object_size.

Tested with ceph on a KASAN and lockdep kernel, cache on ext4.  The first
test is the above.  The second does parallel reads, each followed by
punching a hole, truncating or writing:

                                      before          with the series
  parallel reads, files with zeros    3 of 8          0 of 16
  reads against truncate etc.,
    reads returning wrong data        2               0
    files without any                 31              40

In an earlier run of the second test, on ceph-client/testing and with
collection delayed by 30 ms, collection hit a replaced file 1300 times and
a shortened one 486 times.  All reads were right with the series.

Fixes: c990057233d1 ("cachefiles: Don't rely on backing fs storage map for most use cases")
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/cachefiles/io.c | 22 +++++++++++++++++++---
 1 file changed, 19 insertions(+), 3 deletions(-)

diff --git a/fs/cachefiles/io.c b/fs/cachefiles/io.c
index a8c93d59ece2..c20846da39f7 100644
--- a/fs/cachefiles/io.c
+++ b/fs/cachefiles/io.c
@@ -662,7 +662,8 @@ static void cachefiles_issue_write(struct netfs_io_subrequest *subreq)
  * and, furthermore, is rounded up to the nearest DIO block boundary.
  *
  * Concurrent updates should be protected against by the caller.  Netfslib
- * holds NETFS_ICTX_WB_LOCK as a lock on writeback requests.  DIO writes
+ * holds NETFS_ICTX_WB_LOCK as a lock on writeback requests, but not on requests
+ * that copy data that was read (NETFS_PGPRIV2_COPY_TO_CACHE).  DIO writes
  * invalidate the cookie and caching is kept disabled until all users have
  * unused the cookie.  Writes by fscache_write_to_cache() aren't covered by
  * that; object->size_lock serialises us with those and with resizing.
@@ -683,6 +684,7 @@ static void cachefiles_collect_write(struct netfs_io_request *wreq,
 	bool uncollected;
 	uoff_t end = start + len;
 	uoff_t pad_end;
+	bool copy = wreq->origin == NETFS_PGPRIV2_COPY_TO_CACHE;
 	unsigned int nofs_flags;
 	int ret;
 
@@ -726,6 +728,18 @@ static void cachefiles_collect_write(struct netfs_io_request *wreq,
 		len = 0;
 	}
 
+	/* Copies of data that was read may run in parallel with each other and
+	 * with a truncation.  The size of the backing file when this one was
+	 * started may be out of date or include data of others that isn't
+	 * collected yet, so go by what was collected so far, and leave out what
+	 * was cut off in the meantime.
+	 */
+	if (copy) {
+		old_size = atomic64_read(&object->read_limit);
+		end = umin(end, new_size);
+		start = umin(start, end);
+	}
+
 	/* Zeroth case: Single monolithic files are handled specially.
 	 */
 	if (wreq->origin == NETFS_WRITEBACK_SINGLE) {
@@ -850,8 +864,10 @@ static void cachefiles_collect_write(struct netfs_io_request *wreq,
 	 */
 	object->object_size = umin(read_limit, wreq->i_size);
 
-	/* wreq->i_size and old_size may predate an uncollected write. */
-	if (uncollected)
+	/* wreq->i_size and old_size may predate an uncollected write, and
+	 * wreq->i_size that of a copy may predate another copy.
+	 */
+	if (uncollected || copy)
 		object->object_size = umax(object->object_size, data_to);
 
 	/* Raise the limit at which reads can access the file. */

-- 
2.53.0

