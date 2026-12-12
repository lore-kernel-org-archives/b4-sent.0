From: Xiubo Li <xiubo.li@clyso.com>
Date: Sat, 12 Dec 2026 10:42:01 +0100
Subject: [PATCH] libceph: fail a sparse read whose receive buffer is too
 small
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-libceph-sparse-read-len-v1-1-cf65de98051a@clyso.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQoCMQxA0asMWRuwQUW9irho09SJDLUkowjD3
 N2qy7f4fwEXU3E4DwuYvNT1UTvCZgAeY70Jau4G2tIhUCCcNLG0Eb1Fc0GTmHGSily4HHcUTvu
 UodfNpOj7d75c//ZnugvP3x2s6wfKx8BUewAAAA==
X-Change-ID: 20261212-libceph-sparse-read-len-cfcf842195bd
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>, 
 Milind Changire <mchangir@redhat.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797068524; l=6535;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=N8GZdnOuwYlPYFSHLj72ooxYRB2ws3qdN4tUjBDM7BE=;
 b=MvUX7cwHvj4RBAZc4j6OW9lFli2NZ09VL7rk1fRtgOMNmh/gB2fO1mUviWD+eR3BFovoK5KaV
 Sj1Z1s9ReXICNANLLp3y7gANLk2hFWlTDqufDxkHGolKnfA2mreqm26
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The messenger receives the extents of a sparse read into the reply's
data items, and starts by initializing its cursor for the whole length
the request asked for.  ceph_msg_data_cursor_init() BUGs when that
length is larger than the receive buffer.  Seen with fstests
generic/397 on an el10 (6.12.0-264.16.1.el10_3) kernel:

  kernel BUG at net/ceph/messenger.c:1071!
  Workqueue: ceph-msgr ceph_con_workfn [libceph]
  RIP: 0010:ceph_msg_data_cursor_init+0x34/0x40 [libceph]
  Call Trace:
   read_partial_message
   ceph_con_v1_try_read
   ceph_con_workfn
   process_one_work

The BUG kills the ceph-msgr worker and leaves the OSD connection and
every request on it stuck, and with panic_on_oops (as on the test node
there) it takes the machine down.

The caller there is ceph_netfs_issue_read(): for an encrypted inode it
widens the read to CEPH_FSCRYPT_BLOCK_SIZE boundaries, but pins the
pages from the subrequest's iterator, whose count is not widened, so
a file of 1K or 33K sends a 4K or 36K sparse read with a 1K or 33K
buffer.  Commit 060909278cc0 ("ceph: avoid kernel BUG for encrypted
inode with unaligned file size") fixed that caller and is tagged for
stable; the el10 kernel just does not have it yet, and backporting it
is the fix for that kernel.

libceph itself does not check this, though: get_reply() skips a
non-sparse reply whose data does not fit the preallocated buffer, but
for a sparse read it only uses the length the client asked for, so any
caller that sets up a buffer smaller than the extent it asks for
crashes the messenger the moment the reply comes in, far away from the
code that got it wrong.  Skipping the reply in get_reply() as for a
non-sparse read would not help much: the request would then hang
forever (osd_request_timeout is 0 by default).

Check each sparse read op against its data buffer when the request is
submitted, and fail the request with -EIO if the op asks for more than
the buffer can take, with a rate-limited warning naming the object and
extent, and a one-time stack trace that points at the caller.  The
caller gets an error for its read instead of a dead connection.  As
the check is per op, it also catches a multi-op request where one op's
data would spill into the next op's buffer.  No in-tree caller builds
such requests today: the netfs, sync, direct and fscrypt RMW read paths
all hand in a buffer of at least the extent length.

Tested on a KASAN/lockdep 7.4-rc2 kernel against a vstart cluster,
with ceph.ko/libceph.ko built from the ceph-client tree (base) and
with the fix to ceph_netfs_issue_read() above taken out ("unfixed",
like the el10 kernel).  Seven files of 1K, 4K, 33K, 33000, 65K, 100K
and 8191K in a v2-policy encrypted directory are written, then read
back after a remount:

  variant              ms_mode     result
  unfixed              legacy      kernel BUG at messenger.c, read hangs
  unfixed + patch      legacy      5 unaligned files: EIO and a warning,
                                   aligned 4K/100K files read fine
  base + patch         legacy      7/7 read back correctly
  base + patch         crc/secure  7/7 read back correctly

fstests on the same setup:

  variant              ms_mode     result
  unfixed              legacy      generic/397: kernel BUG, test hangs
  unfixed + patch      legacy      generic/397: fails with EIO and a
                                   warning, no crash
  base                 legacy      -g encrypt: 29 tests, 0 failures
  base + patch         legacy/crc  -g encrypt: 29 tests, 0 failures,
                                   nothing in dmesg

(13 of the 29 tests run there, the others are not run on cephfs or in
this VM, the same set on both sides.)

Fixes: f628d7999727 ("libceph: add sparse read support to OSD client")
Link: https://tracker.ceph.com/issues/84355
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
The crash in the tracker was hit on an el10 kernel that lacks commit
060909278cc0 ("ceph: avoid kernel BUG for encrypted inode with
unaligned file size"); backporting that commit fixes the caller there.
This patch makes libceph fail such a request instead of BUG()ing in the
messenger, should any caller get the buffer size wrong again.
---
 net/ceph/osd_client.c | 36 ++++++++++++++++++++++++++++++++++++
 1 file changed, 36 insertions(+)

diff --git a/net/ceph/osd_client.c b/net/ceph/osd_client.c
index ad1f4e2bf0d2..e892dec2aa49 100644
--- a/net/ceph/osd_client.c
+++ b/net/ceph/osd_client.c
@@ -2423,6 +2423,39 @@ static void maybe_request_map(struct ceph_osd_client *osdc)
 static void complete_request(struct ceph_osd_request *req, int err);
 static void send_map_check(struct ceph_osd_request *req);
 
+/*
+ * The messenger reads the extents of a sparse read into the reply data
+ * items and cannot cope with a requested length larger than the buffer
+ * set up to receive it (ceph_msg_data_cursor_init() BUGs).  That is a
+ * bug in the caller: fail the request instead of the box.
+ */
+static bool sparse_read_overflows(struct ceph_osd_request *req)
+{
+	int i;
+
+	if (!(req->r_flags & CEPH_OSD_FLAG_READ))
+		return false;
+
+	for (i = 0; i < req->r_num_ops; i++) {
+		struct ceph_osd_req_op *op = &req->r_ops[i];
+		u64 data_len;
+
+		if (op->op != CEPH_OSD_OP_SPARSE_READ)
+			continue;
+
+		data_len = ceph_osd_data_length(&op->extent.osd_data);
+		if (op->extent.length > data_len) {
+			pr_warn_ratelimited("%s: %s op %d sparse read %llu~%llu > buffer %llu\n",
+					    __func__, req->r_base_oid.name, i,
+					    op->extent.offset, op->extent.length,
+					    data_len);
+			WARN_ON_ONCE(1);
+			return true;
+		}
+	}
+	return false;
+}
+
 static void __submit_request(struct ceph_osd_request *req, bool wrlocked)
 {
 	struct ceph_osd_client *osdc = req->r_osdc;
@@ -2449,6 +2482,9 @@ static void __submit_request(struct ceph_osd_request *req, bool wrlocked)
 	if (osdc->abort_err) {
 		dout("req %p abort_err %d\n", req, osdc->abort_err);
 		err = osdc->abort_err;
+	} else if (sparse_read_overflows(req)) {
+		dout("req %p sparse read overflows its buffer\n", req);
+		err = -EIO;
 	} else if (osdc->osdmap->epoch < osdc->epoch_barrier) {
 		dout("req %p epoch %u barrier %u\n", req, osdc->osdmap->epoch,
 		     osdc->epoch_barrier);

---
base-commit: 27102e1331bc102fb241ecd79091024b605a566d
change-id: 20261212-libceph-sparse-read-len-cfcf842195bd

Best regards,
--  
Xiubo Li <xiubo.li@clyso.com>

