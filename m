From: Xiubo Li <xiubo.li@clyso.com>
Date: Thu, 17 Dec 2026 06:28:37 +0100
Subject: [PATCH 1/3] libceph: fail a SPARSE_READ reply that carries no
 extent map
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-ceph-osd-read-result-v1-1-7267069bd580@clyso.com>
References: <20261217-ceph-osd-read-result-v1-0-7267069bd580@clyso.com>
In-Reply-To: <20261217-ceph-osd-read-result-v1-0-7267069bd580@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>, stable@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797485332; l=2609;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=S+YzE2GpxQFbBI0h+S8xNDGCUqcIqBAoNMDq+DcVf0E=;
 b=gVhQPUYXLJJFBIDeZ9ba5R5wAyhReYu9NdNe3ATiP73C2sra6T4BU0DncJDUQY70hTi2vv1Ph
 0Pyj2Hh4mrEDBm+zC2iIGudnJJ159+R0DhBAgA3YqlbnfrNdixHvRwy
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The messenger parses the extent map of a sparse read only when the
reply carries data.  A reply without data leaves op->extent.sparse_ext
uninitialized and sparse_ext_cnt at the size of the buffer, and the
callers work out the bytes read from it (ceph_sparse_ext_map_end()) or
decrypt it.  An OSD always sends the extent map, even when there is no
data, so fail such a reply with -EIO.

Tested on a KASAN 7.4-rc2 kernel with -o sparseread and a test-only
hook that sends the sparse read as a plain READ of a hole, so that the
OSD answers with result 0 and no data (4 KiB of data, i_size 16 MiB,
reads at 1 MiB):

  read                    without this patch        with it
  sync 1M (no Fc)         0 bytes, as if at EOF     -EIO
  O_DIRECT preadv 64K     returns 359003648         -EIO
  AIO 64K                 res -1048576              -EIO
  buffered 64K            zeros (1)                 zeros (1)

  (1) the readahead fails, netfs reads the folios again

With leftover data in the extent map buffer, a buffered read hit KASAN
slab-out-of-bounds in netfs_read_unlock_folios().

Fixes: f628d7999727 ("libceph: add sparse read support to OSD client")
Cc: stable@vger.kernel.org
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 net/ceph/osd_client.c | 14 ++++++++++++++
 1 file changed, 14 insertions(+)

diff --git a/net/ceph/osd_client.c b/net/ceph/osd_client.c
index 683695e38ffb..4f058e6c63b3 100644
--- a/net/ceph/osd_client.c
+++ b/net/ceph/osd_client.c
@@ -3856,6 +3856,8 @@ static int decode_MOSDOpReply(const struct ceph_msg *msg, struct MOSDOpReply *m)
 	return -EINVAL;
 }
 
+static u64 sparse_data_requested(struct ceph_osd_request *req);
+
 /*
  * Handle MOSDOpReply.  Set ->r_result and call the callback if it is
  * specified.
@@ -3967,6 +3969,18 @@ static void handle_reply(struct ceph_osd *osd, struct ceph_msg *msg)
 		       le32_to_cpu(msg->hdr.data_len), req->r_tid);
 		goto fail_request;
 	}
+	/*
+	 * A sparse read reply carries the extent map and the data length
+	 * even when there is no data.  Without any data the messenger
+	 * never ran the sparse read state machine, and the extent map of
+	 * each sparse read op is still the uninitialized buffer it was
+	 * handed.
+	 */
+	if (m.result >= 0 && !data_len && sparse_data_requested(req)) {
+		pr_warn_ratelimited("osd%d tid %llu sparse read reply without an extent map\n",
+				    osd->o_osd, req->r_tid);
+		goto fail_request;
+	}
 	dout("%s req %p tid %llu result %d data_len %u\n", __func__,
 	     req, req->r_tid, m.result, data_len);
 

-- 
2.53.0

