From: Xiubo Li <xiubo.li@clyso.com>
Date: Thu, 17 Dec 2026 06:28:38 +0100
Subject: [PATCH 2/3] libceph: don't pass on an OSD reply result that can't
 be right
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-ceph-osd-read-result-v1-2-7267069bd580@clyso.com>
References: <20261217-ceph-osd-read-result-v1-0-7267069bd580@clyso.com>
In-Reply-To: <20261217-ceph-osd-read-result-v1-0-7267069bd580@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>, stable@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797485332; l=3704;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=KBi24CrfrV1F/HFvU3qMyKO8zW4Z6udMd1w5Il8hkFk=;
 b=ZiCKsjUab1yQt3B9G+ZlCENn2vsSQFEDvgXX7BEswc8/Novbu3dpJi5I0vzRa65byipAzP1uK
 lDf9gGY/oczDEcyYVvxUEGPpNmOCJjy8e3GPcqob8mC8oT9+6xBglQ7
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

handle_reply() passes a negative OSD result on as it is, and some
values no OSD sends trip assertions or reach the VFS:

 - -EIOCBQUEUED BUGs in new_sync_read(), and other kernel-internal
   codes reach userspace;
 - -EOLDSNAPC for an AIO read trips BUG_ON(!aio_req->write);
 - a value below -MAX_ERRNO makes read(2) return neither a count nor
   an error;
 - -EAGAIN for a request not sent to a replica trips a WARN_ON.

Fail the request with -EIO for -ERESTARTSYS and below, and for
-EOLDSNAPC without CEPH_OSD_FLAG_ORDERSNAP, which the client never
sets.  Keep resending on -EAGAIN, but warn instead of the WARN_ON.

Tested on a KASAN 7.4-rc2 kernel with a test-only hook that overrides
the result of an OSD reply:

  read, forced result      without this patch          with it
  O_DIRECT read(),         kernel BUG at               -EIO
   -EIOCBQUEUED            fs/read_write.c:494
  O_DIRECT readv, -5000    Python: "[Errno 0] Error"   -EIO
  AIO read, -EOLDSNAPC     kernel BUG at               -EIO
                           fs/ceph/file.c:1387
  O_DIRECT readv, -EAGAIN  WARNING, then 4096          4096, no WARNING

Fixes: 5be0389dac66 ("ceph: re-send AIO write request when getting -EOLDSNAP error")
Fixes: 117d96a04f00 ("libceph: support for balanced and localized reads")
Cc: stable@vger.kernel.org
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 net/ceph/osd_client.c | 27 ++++++++++++++++++++++++++-
 1 file changed, 26 insertions(+), 1 deletion(-)

diff --git a/net/ceph/osd_client.c b/net/ceph/osd_client.c
index 4f058e6c63b3..6ee58c30bcdc 100644
--- a/net/ceph/osd_client.c
+++ b/net/ceph/osd_client.c
@@ -3858,6 +3858,28 @@ static int decode_MOSDOpReply(const struct ceph_msg *msg, struct MOSDOpReply *m)
 
 static u64 sparse_data_requested(struct ceph_osd_request *req);
 
+/*
+ * The result of an OSD reply ends up in r_result, which the callers act
+ * on and pass up, to the VFS too.  Fail a request with -EIO instead of
+ * passing on a result no OSD sends for it: a kernel-internal error code
+ * (-ERESTARTSYS and below, which also covers anything below -MAX_ERRNO:
+ * the client sends no op that reports an offset that way), or
+ * -EOLDSNAPC for a request that didn't set CEPH_OSD_FLAG_ORDERSNAP.
+ */
+static int check_reply_result(struct ceph_osd *osd,
+			      struct ceph_osd_request *req, int result)
+{
+	if (result >= 0)
+		return result;
+	if (result > -ERESTARTSYS &&
+	    (result != -EOLDSNAPC || (req->r_flags & CEPH_OSD_FLAG_ORDERSNAP)))
+		return result;
+
+	pr_warn_ratelimited("osd%d tid %llu unexpected result %d\n",
+			    osd->o_osd, req->r_tid, result);
+	return -EIO;
+}
+
 /*
  * Handle MOSDOpReply.  Set ->r_result and call the callback if it is
  * specified.
@@ -3897,6 +3919,7 @@ static void handle_reply(struct ceph_osd *osd, struct ceph_msg *msg)
 		ceph_msg_dump(msg);
 		goto fail_request;
 	}
+	m.result = check_reply_result(osd, req, m.result);
 	dout("%s req %p tid %llu flags 0x%llx pgid %llu.%x epoch %u attempt %d v %u'%llu uv %llu\n",
 	     __func__, req, req->r_tid, m.flags, m.pgid.pool, m.pgid.seed,
 	     m.epoch, m.retry_attempt, le32_to_cpu(m.replay_version.epoch),
@@ -3944,7 +3967,9 @@ static void handle_reply(struct ceph_osd *osd, struct ceph_msg *msg)
 		 */
 		req->r_t.pgid.pool = 0;
 		req->r_t.pgid.seed = 0;
-		WARN_ON(!req->r_t.used_replica);
+		if (!req->r_t.used_replica)
+			pr_warn_ratelimited("osd%d tid %llu EAGAIN for a request that wasn't sent to a replica\n",
+					    osd->o_osd, req->r_tid);
 		req->r_flags &= ~(CEPH_OSD_FLAG_BALANCE_READS |
 				  CEPH_OSD_FLAG_LOCALIZE_READS);
 		req->r_tid = 0;

-- 
2.53.0

