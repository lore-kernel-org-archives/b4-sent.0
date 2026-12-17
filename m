From: Xiubo Li <xiubo.li@clyso.com>
Date: Thu, 17 Dec 2026 06:28:39 +0100
Subject: [PATCH 3/3] ceph: don't trust the result of an OSD read beyond the
 data it carried
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-ceph-osd-read-result-v1-3-7267069bd580@clyso.com>
References: <20261217-ceph-osd-read-result-v1-0-7267069bd580@clyso.com>
In-Reply-To: <20261217-ceph-osd-read-result-v1-0-7267069bd580@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>, stable@vger.kernel.org, 
 OpenSec Intelligence <security@opensec.in>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797485332; l=4113;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=KvOFV63OkBLxnTnebSPc4u743seNUezSWrWaqETmZ1Y=;
 b=gQDgo9khXlqp8GSOJK7WSyVQHkMYcahmynOKuy26tEfAGhnwRyMJTsv0lDnR4Ftbt/A442azI
 0sakQBG2VEUCYTrQ4xLQaz4ePM+M7tocUbiN2htcYcGtDxdGK3g4yjh
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The read paths take r_result as the number of bytes read without
checking it against the data the reply carried.  An OSD that answers a
READ with a larger result makes:

 - finish_netfs_read() report more than was read: a NULL dereference
   in netfs, or a use-after-free when later replies are received into
   folios netfs already freed;
 - __ceph_sync_read() copy past the end of pages[];
 - ceph_direct_read_write() return 2147483647 for a 4 KiB read;
 - sync and buffered reads return stale kernel memory when the result
   stays within the requested length but exceeds the data received.

Fail a non-sparse read whose result exceeds op->outdata_len with -EIO,
before the read is counted in the metrics.

Tested on a KASAN 7.4-rc2 kernel (init_on_alloc=0) with a test-only
hook that overrides the result of a READ reply; reads as an
unprivileged user:

  case                         without this patch      with it
  buffered, 0x7fffffff         KASAN null-ptr-deref    data right (1)
  sync (no Fc), 0x7fffffff     KASAN OOB, then GPF     -EIO
  readahead, length + 2M (2)   KASAN use-after-free    -EIO or right (1)
  O_DIRECT 4K, 0x7fffffff      returns 2147483647      -EIO
  AIO 4K, 0x7fffffff           returns 4096            -EIO
  sync 4M, length (3)          0.97-1.39 MB stale      -EIO
  buffered, length (3)(4)      7762 B stale in cache   data right (1)

  (1) the readahead fails, netfs reads the folios again
  (2) the reply to the lowest object; the next reply held for 3 s
  (3) the object holds 4 KiB, the rest of i_size is a hole; "stale" is
      the non-zero bytes past 4 KiB (3 runs for sync)
  (4) a 64 KiB read without the patch, three 4 MiB reads with it

Without the hook, buffered, sync, O_DIRECT and AIO reads of 9 files of
0 B to 13 MiB (holes included) match what another client reads, over
msgr1 and msgr2, with and without -o sparseread.

Fixes: f0702876e152 ("ceph: convert ceph_readpage to netfs_readpage")
Cc: stable@vger.kernel.org
Reported-by: OpenSec Intelligence <security@opensec.in>
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/addr.c |  4 ++++
 fs/ceph/file.c | 10 ++++++++++
 2 files changed, 14 insertions(+)

diff --git a/fs/ceph/addr.c b/fs/ceph/addr.c
index 66aeb41d0a73..7c8d0508a8a3 100644
--- a/fs/ceph/addr.c
+++ b/fs/ceph/addr.c
@@ -468,6 +468,10 @@ static void finish_netfs_read(struct ceph_osd_request *req)
 	int err = req->r_result;
 	bool sparse = (op->op == CEPH_OSD_OP_SPARSE_READ);
 
+	/* A READ can't have returned more than the reply carried. */
+	if (!sparse && err > 0 && err > op->outdata_len)
+		err = -EIO;
+
 	ceph_update_read_metrics(&fsc->mdsc->metric, req->r_start_latency,
 				 req->r_end_latency, op->extent.length, err);
 
diff --git a/fs/ceph/file.c b/fs/ceph/file.c
index b3e6da844762..61608a238aac 100644
--- a/fs/ceph/file.c
+++ b/fs/ceph/file.c
@@ -1168,6 +1168,10 @@ ssize_t __ceph_sync_read(struct inode *inode, loff_t *ki_pos,
 		ceph_osdc_start_request(osdc, req);
 		ret = ceph_osdc_wait_request(osdc, req);
 
+		/* A READ can't have returned more than the reply carried. */
+		if (!sparse && ret > 0 && ret > op->outdata_len)
+			ret = -EIO;
+
 		ceph_update_read_metrics(&fsc->mdsc->metric,
 					 req->r_start_latency,
 					 req->r_end_latency,
@@ -1396,6 +1400,8 @@ static void ceph_aio_complete_req(struct ceph_osd_request *req)
 		}
 		rc = -ENOMEM;
 	} else if (!aio_req->write) {
+		if (!sparse && rc > 0 && rc > op->outdata_len)
+			rc = -EIO;
 		if (sparse && rc >= 0)
 			rc = ceph_sparse_ext_map_end(op);
 		if (rc == -ENOENT)
@@ -1677,6 +1683,10 @@ ceph_direct_read_write(struct kiocb *iocb, struct iov_iter *iter,
 		ceph_osdc_start_request(req->r_osdc, req);
 		ret = ceph_osdc_wait_request(&fsc->client->osdc, req);
 
+		/* A READ can't have returned more than the reply carried. */
+		if (!write && !sparse && ret > 0 && ret > op->outdata_len)
+			ret = -EIO;
+
 		if (write) {
 			ceph_update_write_metrics(metric, req->r_start_latency,
 						  req->r_end_latency, len, ret);

-- 
2.53.0

