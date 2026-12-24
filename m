From: Xiubo Li <xiubo.li@clyso.com>
Date: Thu, 24 Dec 2026 09:50:23 +0100
Subject: [PATCH v5] ceph: parallelize object copy in ceph_do_objects_copy()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-b4-ceph-copyfrom-v5-1-8535258f5024@clyso.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/33OQU7DMBAF0KtUXmPkGRvXYcU9EAt7MiFGtI7sE
 hFVuTt2WRBVEcsv/f9mrqJwjlzE8+EqMs+xxHSu4enhIGj053eWsa9ZoEKrjqhkMJJ4GiWlaRl
 yOkly1qmAvbVgRZ1NmYf4fSNf335z+QofTJfmtMYYyyXl5XZzhtb7h59Bguy8IcSuHyzjC30uJ
 T1SOonGz/gHODjuAFgB5VSdg+8N+ntAbwC0O4BuH4TAwaHvvFP3gNkAGnYAUwHtDFCnVQgatsC
 6rj++qN62hQEAAA==
X-Change-ID: 20260720-b4-ceph-copyfrom-c8680b2d6616
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798102234; l=27490;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=unUUwjyzzfio/veZAyRFk+OI3VcH0DVETWYMxqwqtQI=;
 b=DP9oOe35Fts4ZWebcrMElXKJ9EWIyO2wc3O05pwYfyKGKHhaLkqFkYtjZ7oona+ZF8pbCTtnI
 MQCBzh6Zr3uCWpA+e7NLuamfBIrYx1ZDTlKLFEUTs9JLosex/rXxJMC
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ceph_do_objects_copy() sends one COPY_FROM2 request at a time, so the
copy time grows with the sum of the per-object latencies.

Keep up to copyfrom_max_inflight requests in flight instead (default
16, at most 256 and at most the number of objects) and handle their
results in offset order.  The copy is cut short at the first failed
object, as before.

The requests after the failed one may already have written objects past
the EOF that is published, and their data would show up once the file
grows over them.  So these objects are removed again:

 - an object whose copy succeeded is deleted with ASSERT_VER on the
   version COPY_FROM2 returned, so a later write to it is kept;
 - an object whose copy did not run (missing source object, no
   COPY_FROM2 support) is left alone;
 - any other object is deleted unconditionally;
 - object 0 of the file is zeroed instead, to keep the MDS backtrace.

The deletes are sent through the destination mount's OSD client.  Each
holds FILE_WR and FILE_BUFFER references until it completes, so no other
client can grow the file over these objects first, even when the task
is killed.  Each also holds an OSD stopping blocker, so umount waits for
it: a delete sent to an OSD that does not answer keeps umount waiting,
like any write, and one that no OSD can take is aborted once
mount_timeout has passed.  The deletes carry FULL_TRY, so they also run
on a full pool.  While a delete waits for an OSD, writes from other
clients wait for the caps.

Removing objects is only safe past EOF, so the window is only used when
the copy starts at or beyond EOF and that EOF is authoritative: FILE_SHARED
or FILE_EXCL issued and a FILE_BUFFER reference held, which keeps the
filelock out of MIX.  All other copies are serial, as before.

copy_file_range() of a new file incl. fsync, 7.4.0-rc2 KASAN kernel,
vstart (memstore, 3 OSDs, 1 active + 2 standby MDS), interleaved runs
(ABBA, 3 x 8 runs per side), seconds:

  size   before (serial)              after (window 16)
         p50  p90  p95  p99  max      p50  p90  p95  p99  max
  64M    0.32 0.49 1.28 1.45 1.45     0.13 0.18 0.18 0.23 0.23
  1G     5.14 7.23 7.38 13.67 13.67   1.80 2.07 2.84 3.39 3.39

A 256M copy on a slow BlueStore OSD (~10 MB/s): 25.6s serial, 11.7s in
parallel (p50, without fsync, earlier version with the same success
path).

Failures were tested with fault injection.  The cases covered:

 - a missing source object (sparse files);
 - allocation failures;
 - a delayed cleanup racing with other clients and with a second writer
   on the same client;
 - client eviction;
 - SIGKILL with all requests stuck in stopped OSDs;
 - umount with every OSD down, also past mount_timeout;
 - unlink during the cleanup;
 - a copy between two mounts;
 - a full pool quota;
 - truncate, extend and the MIX state.

Data past the published EOF reads back as zeros and no other writer's
data is lost.

Some objects can still be left behind past EOF:

 - by a cleanup that fails (reported with a warning);
 - by a client crash;
 - by a delete that umount aborts;
 - by a delete that libceph drops when the pool fills up.

An object that another process on the same client writes after its
copy is kept, with a warning.

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
v5 drops the client-side i_truncate_seq bump of v4.  A failed parallel
copy now removes the objects it may have written past EOF, while it
still holds the caps that stop other clients from growing the file over
them.  The test results and the performance comparison are in the
commit message.
---
Changes in v5:
- Drop the i_truncate_seq bump of v4.  It forged MDS-owned state: other
  clients' later writes to an object this client had written were cut
  by the OSD as old writes, a later truncate on this client was
  ignored, and the objects stayed visible to other clients.  Copying a
  sparse file was enough to hit it (COPY_FROM2 on a hole fails with
  -ENOENT).
- Instead, after a failed parallel copy, remove the objects from the
  failed one to the end of the window:
  - an object whose copy succeeded is deleted with ASSERT_VER;
  - one whose copy did not run (-ENOENT, -EOPNOTSUPP) is left alone;
  - any other object is deleted unconditionally;
  - object 0 is zeroed instead, to keep the MDS backtrace.
- Each delete holds FILE_WR/FILE_BUFFER references and an OSD stopping
  blocker until it completes.  It is sent with FULL_TRY through the
  destination mount's OSD client.
- umount aborts deletes that are still pending after mount_timeout, and
  flushes the inode work their callbacks queued.
- Parallelize only when the copy starts at or beyond EOF and that EOF is
  authoritative (FILE_SHARED or FILE_EXCL issued, FILE_BUFFER held).  In
  the MIX state v4 could overwrite data another client had just written
  past the stale i_size.
- Fix a NULL pointer dereference on a request allocation failure with
  nothing in flight.
- Clamp copyfrom_max_inflight to the number of objects and to 256.
- Link to v4: https://patch.msgid.link/20260831-b4-ceph-copyfrom-v4-1-3841c930bb31@clyso.com

Changes in v4:
- Fix the 32-bit build break reported by Ilya: replace tail/head %
  max_inflight with div_u64_rem() when indexing the reqs[] ring buffer
  (u64 % u32 pulled in libgcc __umoddi3 on 32-bit).
- Address Alex's NACK: on first failure in parallel mode, bump
  i_truncate_seq and set i_truncate_size to the published EOF (partial
  copy: orig_dst_off + first_fail_obj * object_size, exactly what the
  caller publishes via ceph_inode_set_size(); total failure: the
  orig_dst_size snapshot taken at entry).  This replaces the previous
  per-object truncate of speculative writes.  orig_dst_size is now
  snapshotted once at entry and used for both the parallel-mode gate and
  the truncate boundary.
- READ_ONCE() the copyfrom_max_inflight snapshot.
- Found and fixed during testing: the failure path marked FILE_WR dirty
  and flushed caps, consuming the caller's preallocated cap flush; the
  caller's subsequent __ceph_mark_dirty_caps() then re-dirtied the caps
  with no preallocated flush at hand, tripping
  BUG_ON(!ci->i_prealloc_cap_flush) in __mark_caps_flushing() when the
  file was closed.  The failure path now only bumps truncate_seq/size
  under i_ceph_lock; the caller's existing set_size + mark_dirty + flush
  machinery handles publication for partial copies, and total failures
  need no flush at all.
- Link to v3: https://patch.msgid.link/20260826-b4-ceph-copyfrom-v3-1-9bbeb82a9a80@clyso.com

Changes in v3:
- use div_u64_rem() instead of direct 64-bit modulo when computing
  the reqs[] ring-buffer slot, fixing the 32-bit build (modpost:
  "__umoddi3" undefined) reported by Ilya
- Link to v2: https://patch.msgid.link/20260817-b4-ceph-copyfrom-v2-1-08029d1ad42a@clyso.com

Changes in v2:
- Address review comments from Alex Markuze:
- Fix a use-after-free in the drain loop: clear the ring-buffer slot
  after putting the request, and stop draining once all in-flight
  requests have been waited on.
- Snapshot copyfrom_max_inflight once per call (clamped to >= 1) and
  use it for all window bookkeeping, so a concurrent sysfs write can
  no longer shift the window bounds mid-copy.
- Track request-allocation failures separately so they never mask a
  real I/O error from an earlier in-flight request.
- Only parallelize copies that start at or beyond the destination EOF.
  Copies into the middle of an existing file are submitted serially
  (window of 1), so a failed copy can never leave destination objects
  written past the failure point inside the file.  This assumes the
  destination size is stable during the copy: CephFS does not serialize
  concurrent size updates (FILE_WR caps are shared among clients and no
  inode/MDS lock is held across the copies), and concurrent
  modification is outside copy_file_range()'s guarantees.
- Widen the object indices to u64 to avoid overflow for very large
  copies with small object sizes.
- Link to v1: https://patch.msgid.link/20260720-b4-ceph-copyfrom-v1-1-9a4c229df6e2@clyso.com
---
 fs/ceph/file.c  | 441 ++++++++++++++++++++++++++++++++++++++++++++++++++------
 fs/ceph/super.c |  15 ++
 2 files changed, 412 insertions(+), 44 deletions(-)

diff --git a/fs/ceph/file.c b/fs/ceph/file.c
index b3e6da844762..7c13949c8a11 100644
--- a/fs/ceph/file.c
+++ b/fs/ceph/file.c
@@ -12,6 +12,7 @@
 #include <linux/falloc.h>
 #include <linux/iversion.h>
 #include <linux/ktime.h>
+#include <linux/math64.h>
 #include <linux/splice.h>
 
 #include "super.h"
@@ -3057,76 +3058,428 @@ ceph_alloc_copyfrom_request(struct ceph_osd_client *osdc,
 	return ERR_PTR(ret);
 }
 
+/*
+ * Default maximum number of in-flight COPY_FROM2 requests.  Can be
+ * overridden at module load time or at runtime via sysfs through the
+ * copyfrom_max_inflight parameter.  The value is snapshotted per
+ * copy_file_range call, so a runtime change only affects new copies.
+ *
+ * Higher values improve throughput over high-latency links, but too many
+ * concurrent requests can saturate OSD disk queues, especially in small
+ * clusters.  Tune this to match the number of OSDs and their concurrency
+ * capability.  For most clusters 16--64 is a reasonable range.  Values
+ * above COPYFROM_MAX_INFLIGHT_LIMIT are clamped to it.
+ */
+#define COPYFROM_MAX_INFLIGHT_LIMIT	256
+static unsigned int copyfrom_max_inflight = 16;
+module_param(copyfrom_max_inflight, uint, 0644);
+MODULE_PARM_DESC(copyfrom_max_inflight,
+		 "Maximum in-flight COPY_FROM2 requests per copy_file_range call (max 256)");
+
+/*
+ * Whether the size of the destination is authoritative and stays so for
+ * the whole copy: with FILE_SHARED or FILE_EXCL issued no other client
+ * can hold FILE_WR, so nobody else can be extending the file past the
+ * i_size returned in *size.  Those bits carry no reference, though; the
+ * FILE_BUFFER reference in @got is what keeps the MDS from moving the
+ * filelock to MIX (and other writers in) until it is put.
+ */
+static bool ceph_copyfrom_size_stable(struct ceph_inode_info *ci, int got,
+				      u64 *size)
+{
+	bool ret;
+
+	if (!(got & CEPH_CAP_FILE_BUFFER))
+		return false;
+
+	spin_lock(&ci->i_ceph_lock);
+	ret = __ceph_caps_issued(ci, NULL) &
+	      (CEPH_CAP_FILE_SHARED | CEPH_CAP_FILE_EXCL);
+	*size = i_size_read(&ci->netfs.inode);
+	spin_unlock(&ci->i_ceph_lock);
+	return ret;
+}
+
+/*
+ * Build a request deleting a destination object written past the first
+ * failure of a parallel copy.  With a non-zero 'ver' (the user_version
+ * COPY_FROM2 gave the object, i.e. that of the source object) the delete
+ * is guarded by ASSERT_VER, so an object written since then is left
+ * alone; only a copy from a source object with the same user_version
+ * would match.  Without it the outcome of the copy is unknown and the
+ * object is deleted unconditionally; it lies past the EOF the copy
+ * publishes.  Object 0 of the file is zeroed instead, so that its
+ * xattrs stay: unless the copy ran, they hold the backtrace the MDS
+ * wrote.
+ *
+ * Each request holds its own FILE_WR and FILE_BUFFER references and an
+ * OSD stopping blocker, dropped by its completion callback, so the caps
+ * stay with this client until the object is gone even if the copying
+ * task dies without waiting, and umount waits for the request (and
+ * aborts it once mount_timeout has passed).  FULL_TRY lets the OSD run
+ * the delete when the pool or the cluster is full, which is when a copy
+ * fails most often.
+ */
+#define COPYFROM_CLEANUP_CAPS	(CEPH_CAP_FILE_WR | CEPH_CAP_FILE_BUFFER)
+
+static void ceph_copyfrom_cleanup_finish(struct ceph_osd_request *req)
+{
+	struct inode *inode = req->r_inode;
+	struct ceph_mds_client *mdsc = ceph_inode_to_fs_client(inode)->mdsc;
+
+	/* the inode may go away once its references are put */
+	ceph_put_cap_refs_async(ceph_inode(inode), COPYFROM_CLEANUP_CAPS);
+	ceph_dec_osd_stopping_blocker(mdsc);
+}
+
+static struct ceph_osd_request *
+ceph_alloc_copyfrom_cleanup_request(struct ceph_osd_client *osdc,
+				    struct ceph_inode_info *ci,
+				    struct ceph_object_id *dst_oid,
+				    struct ceph_object_locator *dst_oloc,
+				    u64 dst_objnum, u32 object_size,
+				    u64 ver)
+{
+	struct ceph_fs_client *fsc = ceph_inode_to_fs_client(&ci->netfs.inode);
+	struct ceph_osd_request *req;
+	unsigned int which = 0;
+	int ret;
+
+	req = ceph_osdc_alloc_request(osdc, NULL, ver ? 2 : 1, false,
+				      GFP_KERNEL);
+	if (!req)
+		return ERR_PTR(-ENOMEM);
+
+	req->r_flags = CEPH_OSD_FLAG_WRITE | CEPH_OSD_FLAG_FULL_TRY;
+	ceph_oloc_copy(&req->r_t.base_oloc, dst_oloc);
+	ceph_oid_copy(&req->r_t.base_oid, dst_oid);
+
+	if (ver) {
+		osd_req_op_init(req, which, CEPH_OSD_OP_ASSERT_VER, 0);
+		req->r_ops[which].assert_ver.ver = ver;
+		which++;
+	}
+	if (dst_objnum)
+		osd_req_op_init(req, which, CEPH_OSD_OP_DELETE, 0);
+	else
+		osd_req_op_extent_init(req, which, CEPH_OSD_OP_ZERO, 0,
+				       object_size, 0, 0);
+
+	ret = ceph_osdc_alloc_messages(req, GFP_KERNEL);
+	if (!ret && !ceph_inc_osd_stopping_blocker(fsc->mdsc))
+		ret = -EIO;
+	if (ret) {
+		ceph_osdc_put_request(req);
+		return ERR_PTR(ret);
+	}
+
+	/* the caller holds both, so taking more refs is safe */
+	ceph_get_cap_refs(ci, COPYFROM_CLEANUP_CAPS);
+	req->r_inode = &ci->netfs.inode;
+	req->r_callback = ceph_copyfrom_cleanup_finish;
+	return req;
+}
+
 static ssize_t ceph_do_objects_copy(struct ceph_inode_info *src_ci, u64 *src_off,
 				    struct ceph_inode_info *dst_ci, u64 *dst_off,
-				    struct ceph_fs_client *fsc,
+				    int dst_got, struct ceph_fs_client *fsc,
 				    size_t len, unsigned int flags)
 {
 	struct ceph_object_locator src_oloc, dst_oloc;
 	struct ceph_object_id src_oid, dst_oid;
-	struct ceph_osd_client *osdc;
+	struct ceph_osd_client *osdc, *dst_osdc;
+	struct ceph_osd_request **reqs = NULL;
 	struct ceph_osd_request *req;
 	ssize_t bytes = 0;
 	u64 src_objnum, src_objoff, dst_objnum, dst_objoff;
 	u32 src_objlen, dst_objlen;
 	u32 object_size = src_ci->i_layout.object_size;
 	struct ceph_client *cl = fsc->client;
+	u64 orig_src_off = *src_off;
+	u64 orig_dst_off = *dst_off;
+	u64 orig_dst_size;
+	u64 num_objects, head = 0, tail = 0, i;
+	u64 first_fail_obj = U64_MAX, alloc_fail_obj = U64_MAX;
+	unsigned int max_inflight;
+	int first_fail_err = 0, alloc_fail_err = 0;
+	unsigned int inflight = 0, cleanup_failed = 0, cleanup_kept = 0;
+	u64 ver;
+	u32 slot, rem;
 	int ret;
+	bool have_eopnotsupp = false;
 
 	src_oloc.pool = src_ci->i_layout.pool_id;
 	src_oloc.pool_ns = ceph_try_get_string(src_ci->i_layout.pool_ns);
 	dst_oloc.pool = dst_ci->i_layout.pool_id;
 	dst_oloc.pool_ns = ceph_try_get_string(dst_ci->i_layout.pool_ns);
 	osdc = &fsc->client->osdc;
+	/* the source and the destination may be on different mounts */
+	dst_osdc = &ceph_inode_to_fs_client(&dst_ci->netfs.inode)->client->osdc;
 
-	while (len >= object_size) {
-		ceph_calc_file_object_mapping(&src_ci->i_layout, *src_off,
-					      object_size, &src_objnum,
-					      &src_objoff, &src_objlen);
-		ceph_calc_file_object_mapping(&dst_ci->i_layout, *dst_off,
-					      object_size, &dst_objnum,
-					      &dst_objoff, &dst_objlen);
-		ceph_oid_init(&src_oid);
-		ceph_oid_printf(&src_oid, "%llx.%08llx",
-				ceph_ino(&src_ci->netfs.inode), src_objnum);
-		ceph_oid_init(&dst_oid);
-		ceph_oid_printf(&dst_oid, "%llx.%08llx",
-				ceph_ino(&dst_ci->netfs.inode), dst_objnum);
-		/* Do an object remote copy */
-		req = ceph_alloc_copyfrom_request(osdc, ceph_snap(&src_ci->netfs.inode),
-						  &src_oid, &src_oloc,
-						  &dst_oid, &dst_oloc,
-						  dst_ci->i_truncate_seq,
-						  dst_ci->i_truncate_size);
-		if (IS_ERR(req))
-			ret = PTR_ERR(req);
-		else {
+	num_objects = len / object_size;
+	if (!num_objects)
+		goto out;
+
+	/*
+	 * Snapshot the window size once.  A concurrent sysfs write to
+	 * copyfrom_max_inflight must not be able to shift the window bounds
+	 * mid-copy: that would corrupt the ring-buffer bookkeeping and could
+	 * index past reqs[].
+	 *
+	 * Parallel requests can write destination objects beyond the first
+	 * failure before the failure is detected.  Those objects lie past
+	 * the result that will be published, but they would become visible
+	 * if the file later grows past them, so they are deleted again
+	 * before the caps are released (see the cleanup below).  That is
+	 * only safe when every object of the copy lies past EOF, so the
+	 * copy must start at or beyond the destination EOF, and that EOF
+	 * must be authoritative for the whole copy (FILE_SHARED or
+	 * FILE_EXCL issued, FILE_BUFFER held): in the MIX state another
+	 * client may have written past the i_size seen here.  Other
+	 * copies are submitted serially (window of 1), so a failed copy
+	 * never writes past the failing object.
+	 */
+	max_inflight = clamp_t(u64, READ_ONCE(copyfrom_max_inflight), 1,
+			       min_t(u64, num_objects,
+				     COPYFROM_MAX_INFLIGHT_LIMIT));
+	if (!ceph_copyfrom_size_stable(dst_ci, dst_got, &orig_dst_size) ||
+	    orig_dst_off < orig_dst_size)
+		max_inflight = 1;
+
+	reqs = kvmalloc_array(max_inflight, sizeof(*reqs), GFP_KERNEL);
+	if (!reqs) {
+		bytes = -ENOMEM;
+		goto out;
+	}
+
+	/*
+	 * Sliding window: submit requests up to max_inflight, then wait for
+	 * the oldest in-flight request to complete before submitting more.
+	 * The reqs[] ring buffer is indexed by (slot % max_inflight), so
+	 * memory is bounded to max_inflight regardless of num_objects.
+	 * tail is one past the last submitted object and head the oldest
+	 * object not yet drained, so every object in [head, tail) has a
+	 * live request in its slot: the loop simply stops at head == tail
+	 * once submission can no longer continue.  Requests already in
+	 * the window are drained before returning.
+	 */
+	while (head < tail ||
+	       (tail < num_objects &&
+		first_fail_obj == U64_MAX && alloc_fail_obj == U64_MAX)) {
+		/* Submit new requests while the window has room */
+		while (tail < num_objects &&
+		       first_fail_obj == U64_MAX && alloc_fail_obj == U64_MAX &&
+		       inflight < max_inflight) {
+			u64 object_src_off = orig_src_off +
+					     (u64)tail * object_size;
+			u64 object_dst_off = orig_dst_off +
+					     (u64)tail * object_size;
+
+			ceph_calc_file_object_mapping(&src_ci->i_layout,
+						      object_src_off,
+						      object_size,
+						      &src_objnum,
+						      &src_objoff,
+						      &src_objlen);
+			ceph_calc_file_object_mapping(&dst_ci->i_layout,
+						      object_dst_off,
+						      object_size,
+						      &dst_objnum,
+						      &dst_objoff,
+						      &dst_objlen);
+			ceph_oid_init(&src_oid);
+			ceph_oid_printf(&src_oid, "%llx.%08llx",
+					ceph_ino(&src_ci->netfs.inode),
+					src_objnum);
+			ceph_oid_init(&dst_oid);
+			ceph_oid_printf(&dst_oid, "%llx.%08llx",
+					ceph_ino(&dst_ci->netfs.inode),
+					dst_objnum);
+
+			/* Do an object remote copy */
+			div_u64_rem(tail, max_inflight, &rem);
+			slot = rem;
+			req = ceph_alloc_copyfrom_request(osdc,
+						ceph_snap(&src_ci->netfs.inode),
+						&src_oid, &src_oloc,
+						&dst_oid, &dst_oloc,
+						dst_ci->i_truncate_seq,
+						dst_ci->i_truncate_size);
+			if (IS_ERR(req)) {
+				/*
+				 * Remember the allocation failure and stop
+				 * submitting.  The failed object does not
+				 * enter the ring: tail stays one past the
+				 * last submitted object.  In-flight
+				 * requests may still carry a real I/O
+				 * error for an earlier object; the drain
+				 * loop records it and it takes precedence
+				 * over this failure when the result is
+				 * reported.
+				 */
+				alloc_fail_obj = tail;
+				alloc_fail_err = PTR_ERR(req);
+				break;
+			}
 			ceph_osdc_start_request(osdc, req);
-			ret = ceph_osdc_wait_request(osdc, req);
-			ceph_update_copyfrom_metrics(&fsc->mdsc->metric,
-						     req->r_start_latency,
-						     req->r_end_latency,
-						     object_size, ret);
-			ceph_osdc_put_request(req);
+			reqs[slot] = req;
+			tail++;
+			inflight++;
 		}
-		if (ret) {
-			if (ret == -EOPNOTSUPP) {
-				fsc->have_copy_from2 = false;
-				pr_notice_client(cl,
-					"OSDs don't support copy-from2; disabling copy offload\n");
+
+		/*
+		 * Nothing in flight: submission stopped on an allocation
+		 * failure with every earlier request already drained.
+		 */
+		if (head == tail)
+			break;
+
+		/*
+		 * Wait for the oldest in-flight request (FIFO order).
+		 * This is required for correctness: we must determine the
+		 * first failure in object-offset order to know how many
+		 * bytes were successfully copied.  It does not hurt
+		 * performance because all requests in the window are
+		 * submitted concurrently -- later requests complete in
+		 * the background while we wait, so the wall-clock time
+		 * is dominated by the slowest request, not the sum.
+		 */
+		div_u64_rem(head, max_inflight, &rem);
+		slot = rem;
+		ret = ceph_osdc_wait_request(osdc, reqs[slot]);
+		ver = reqs[slot]->r_version;
+		ceph_update_copyfrom_metrics(&fsc->mdsc->metric,
+					     reqs[slot]->r_start_latency,
+					     reqs[slot]->r_end_latency,
+					     object_size, ret);
+		ceph_osdc_put_request(reqs[slot]);
+		reqs[slot] = NULL;
+		inflight--;
+
+		if (ret == -EOPNOTSUPP)
+			have_eopnotsupp = true;
+
+		if (ret < 0 && first_fail_obj == U64_MAX) {
+			first_fail_obj = head;
+			first_fail_err = ret;
+		}
+		if (ret)
+			doutc(cl, "object %llu returned %d\n", head, ret);
+
+		/*
+		 * Past the first failure of a parallel copy, queue the
+		 * deletion of the object, unless the OSD reported that the
+		 * copy did not run (a missing source object, or no
+		 * COPY_FROM2 support).  No copy request is submitted after
+		 * a failure and [first_fail_obj, tail) spans at most one
+		 * window, so the cleanup request can take the slot of the
+		 * copy request just drained.
+		 */
+		if (max_inflight > 1 && first_fail_obj <= head &&
+		    ret != -ENOENT && ret != -EOPNOTSUPP) {
+			ceph_calc_file_object_mapping(&dst_ci->i_layout,
+						      orig_dst_off +
+						      head * object_size,
+						      object_size,
+						      &dst_objnum,
+						      &dst_objoff,
+						      &dst_objlen);
+			ceph_oid_init(&dst_oid);
+			ceph_oid_printf(&dst_oid, "%llx.%08llx",
+					ceph_ino(&dst_ci->netfs.inode),
+					dst_objnum);
+			req = ceph_alloc_copyfrom_cleanup_request(dst_osdc,
+						dst_ci, &dst_oid, &dst_oloc,
+						dst_objnum, object_size,
+						ret ? 0 : ver);
+			if (IS_ERR(req)) {
+				cleanup_failed++;
+			} else {
+				ceph_osdc_start_request(dst_osdc, req);
+				reqs[slot] = req;
 			}
-			doutc(cl, "returned %d\n", ret);
-			if (bytes <= 0)
-				bytes = ret;
-			goto out;
 		}
-		len -= object_size;
-		bytes += object_size;
-		*src_off += object_size;
-		*dst_off += object_size;
+		head++;
+	}
+
+	/*
+	 * Wait for the cleanup.  A dying task does not wait, and the wait
+	 * never cancels a request: each one keeps its own cap references
+	 * until it completes, so no other client can extend the file over
+	 * these objects before they are gone.
+	 */
+	if (max_inflight > 1 && first_fail_obj < tail) {
+		for (i = first_fail_obj; i < tail; i++) {
+			div_u64_rem(i, max_inflight, &rem);
+			slot = rem;
+			req = reqs[slot];
+			if (!req)
+				continue;
+			reqs[slot] = NULL;
+			if (fatal_signal_pending(current) ||
+			    wait_for_completion_killable(&req->r_completion)) {
+				ceph_osdc_put_request(req);
+				continue;
+			}
+			ret = req->r_result;
+			ceph_osdc_put_request(req);
+			/* -ERANGE/-EOVERFLOW: modified by another writer */
+			if (ret == -ERANGE || ret == -EOVERFLOW)
+				cleanup_kept++;
+			else if (ret && ret != -ENOENT)
+				cleanup_failed++;
+			doutc(cl, "cleanup of object %llu returned %d\n",
+			      i, ret);
+		}
+		if (cleanup_failed)
+			pr_warn_client(cl,
+				"%llx.%llx: failed to remove %u object(s) past EOF after a failed copy\n",
+				ceph_vinop(&dst_ci->netfs.inode),
+				cleanup_failed);
+		if (cleanup_kept)
+			pr_warn_client(cl,
+				"%llx.%llx: kept %u object(s) written during a failed copy, they may hold copied data\n",
+				ceph_vinop(&dst_ci->netfs.inode),
+				cleanup_kept);
+	}
+
+	/*
+	 * Determine bytes copied: all objects before the first failure
+	 * succeeded.  An allocation failure is only reported if no earlier
+	 * in-flight request failed, so a real I/O error is never masked by
+	 * -ENOMEM.
+	 */
+	if (first_fail_obj == U64_MAX && alloc_fail_obj != U64_MAX) {
+		first_fail_obj = alloc_fail_obj;
+		first_fail_err = alloc_fail_err;
+	}
+
+	if (first_fail_obj == U64_MAX)
+		bytes = (ssize_t)num_objects * object_size;
+	else if (first_fail_obj == 0)
+		bytes = first_fail_err;
+	else
+		bytes = (ssize_t)first_fail_obj * object_size;
+
+	/*
+	 * Deferred until after the drain loop, but safe: once EOPNOTSUPP
+	 * is observed no further requests are submitted, and requests
+	 * already in the window are drained before this function returns.
+	 * The flag is cleared here, so no COPY_FROM2 request can be sent
+	 * against it afterwards.
+	 */
+	if (have_eopnotsupp) {
+		fsc->have_copy_from2 = false;
+		pr_notice_client(cl,
+			"OSDs don't support copy-from2; disabling copy offload\n");
 	}
 
+	if (bytes > 0) {
+		*src_off = orig_src_off + bytes;
+		*dst_off = orig_dst_off + bytes;
+	}
 out:
+	kvfree(reqs);
 	ceph_oloc_destroy(&src_oloc);
 	ceph_oloc_destroy(&dst_oloc);
 	return bytes;
@@ -3284,7 +3637,7 @@ static ssize_t __ceph_copy_file_range(struct file *src_file, loff_t src_off,
 
 	size = i_size_read(dst_inode);
 	bytes = ceph_do_objects_copy(src_ci, &src_off, dst_ci, &dst_off,
-				     src_fsc, len, flags);
+				     dst_got, src_fsc, len, flags);
 	if (bytes <= 0) {
 		if (!ret)
 			ret = bytes;
diff --git a/fs/ceph/super.c b/fs/ceph/super.c
index 1d6400b5fb30..b113b350cf68 100644
--- a/fs/ceph/super.c
+++ b/fs/ceph/super.c
@@ -1692,6 +1692,21 @@ static void ceph_kill_sb(struct super_block *s)
 			pr_warn_client(cl, "umount was killed, %ld\n", timeleft);
 	}
 
+	/*
+	 * An OSD request still holding a blocker, e.g. a copy cleanup whose
+	 * OSDs did not come back in time, would complete after the client
+	 * is gone: abort it, so that its callback runs now.  No new blocker
+	 * can be taken any more, and an aborted request is completed from
+	 * the OSD client's completion workqueue right away.
+	 */
+	if (atomic_read(&mdsc->stopping_blockers)) {
+		ceph_osdc_abort_requests(&fsc->client->osdc, -EIO);
+		wait_for_completion(&mdsc->stopping_waiter);
+	}
+
+	/* the callbacks may have queued inode work that holds the inodes */
+	flush_workqueue(fsc->inode_wq);
+
 	mdsc->stopping = CEPH_MDSC_STOPPING_FLUSHED;
 	kill_anon_super(s);
 

---
base-commit: 44e42d117715711c86ac37ede5a11e52dc819903
change-id: 20260720-b4-ceph-copyfrom-c8680b2d6616

Best regards,
--  
Xiubo Li <xiubo.li@clyso.com>

