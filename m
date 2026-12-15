From: =?utf-8?q?Tom=C3=A1s_Senart?= <ts@perfloop.ai>
Date: Tue, 15 Dec 2026 04:02:00 +0100
Subject: [PATCH] io_uring/net: don't append bundle recv after dropping ring
 lock
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261215-gx7q-bundle-recv-contig-v1-1-cfd479eecfe6@perfloop.ai>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMUQ6CMBAFr0L221ULCuJVjDFtWcoas9UtEBLC3
 QX9nJc3M0MiZUpwzWZQGjlxlBXMLgPfWQmE3KwM+TEvTW7OGKbqg26Q5kWo5Ef0UXoOWDtzaV1
 JRVt4WO23UsvTr3y7/zkN7km+33Lbw9lE6NSK77YpKgeWA8fHoCwBq/0JluULV3q4IKEAAAA=
X-Change-ID: 20261215-gx7q-bundle-recv-contig-9b18fb6e3f3c
To: Jens Axboe <axboe@kernel.dk>
Cc: io-uring@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, =?utf-8?q?Tom=C3=A1s_Senart?= <ts@perfloop.ai>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797303720; l=5357;
 i=ts@perfloop.ai; s=linux-zswap-send; h=from:subject:message-id;
 bh=jZurMg2CEkW/RZFM6WY/LattpGVBCokXOk5t/EWsQF8=;
 b=xyq5DS5zrM3Tx2tFj0f7Kk9qWTbBOCNIRAT8XtqhnjJtmbJim6Dmthp9AcuwDU2/eA2r3+2Qi
 wPAPJlVuwEVDcSCFrveZ7nYAeiXDwaBxGiyt+qNp6qk3uOKk/5u5Hwt
X-Developer-Key: i=ts@perfloop.ai; a=ed25519;
 pk=b+DBayzsW8pO9vRMlsrjlegfP4eogiqFEXM4mEKusH8=
X-Endpoint-Received: by B4 Relay for ts@perfloop.ai/linux-zswap-send with auth_id=1492
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A bundled receive completion reports a single starting buffer ID and
total byte count, so every buffer appended onto that completion must be
contiguous in the provided buffer ring.

In io_recv_finish(), the IORING_RECV_RETRY append path does not check
whether the ring buffer list is still held under the current uring_lock
(sel->buf_list != NULL). After a partial MSG_WAITALL receive commits its
initial buffer in io_net_kbuf_recyle() and suspends, or after an
unlocked io-wq selection commits its buffer and drops uring_lock,
another request sharing the same buffer group can consume the next ring
slot. When the first receive finishes its buffer with msg_inq > 1,
io_recv_finish() loops to select a later, non-contiguous buffer and
emits one combined CQE starting at the first buffer ID. Callers walking
contiguous buffers from that ID read another socket's buffer and never
see the appended buffer, leaking it.

The same break in contiguity occurs in io_recv() if the follow-up pass
of an active IORING_RECV_RETRY receives -EAGAIN: recycling the unused
second buffer and returning IOU_RETRY drops uring_lock while the first
buffer is already committed, allowing a non-contiguous selection on
resume.

Require sel->buf_list to be non-NULL before starting a bundle-append
retry in io_recv_finish(). When an active IORING_RECV_RETRY pass
recycles its uncommitted buffer on -EAGAIN, complete immediately with
sr->done_io instead of suspending (leaving multishot requests armed for
poll), and preserve the first pass's IORING_CQE_F_BUF_MORE flag when
the retry pass consumes no bytes.

Single-pass contiguous bundle aggregation and ordinary non-bundled
MSG_WAITALL receives are unchanged. IOSQE_ASYNC and legacy
IORING_OP_PROVIDE_BUFFERS bundle receives now complete with one buffer
per CQE, which is required to keep buffer IDs contiguous.

This patch was drafted and tested in QEMU with Perfloop.

Fixes: 7c71a0af81ba ("io_uring/net: improve recv bundles")
Fixes: 41b70df5b38b ("io_uring/net: commit partial buffers on retry")
Fixes: ed46f39c47eb ("io_uring/net: inherit IORING_CQE_F_BUF_MORE across bundle recv retries")
Cc: stable@vger.kernel.org
Assisted-by: Perfloop
Signed-off-by: Tomás Senart <ts@perfloop.ai>
---
 io_uring/net.c | 30 ++++++++++++++++++++++--------
 1 file changed, 22 insertions(+), 8 deletions(-)

diff --git a/io_uring/net.c b/io_uring/net.c
index 1da762f68..562098d1f 100644
--- a/io_uring/net.c
+++ b/io_uring/net.c
@@ -858,8 +858,7 @@ int io_recvmsg_prep(struct io_kiocb *req, const struct io_uring_sqe *sqe)
 }
 
 /* bits to clear in old and inherit in new cflags on bundle retry */
-#define CQE_F_MASK	(IORING_CQE_F_SOCK_NONEMPTY|IORING_CQE_F_MORE|\
-			 IORING_CQE_F_BUF_MORE)
+#define CQE_F_MASK	(IORING_CQE_F_SOCK_NONEMPTY | IORING_CQE_F_MORE)
 
 /*
  * Finishes io_recv and io_recvmsg.
@@ -898,8 +897,13 @@ static inline bool io_recv_finish(struct io_kiocb *req,
 		size_t this_ret = sel->val - sr->done_io;
 
 		cflags |= io_put_kbufs(req, consumed, sel->buf_list, io_bundle_nbufs(kmsg, consumed));
-		if (sr->flags & IORING_RECV_RETRY)
-			cflags = req->cqe.flags | (cflags & CQE_F_MASK);
+		if (sr->flags & IORING_RECV_RETRY) {
+			if (consumed > 0)
+				cflags = (req->cqe.flags & ~IORING_CQE_F_BUF_MORE) |
+					 (cflags & (CQE_F_MASK | IORING_CQE_F_BUF_MORE));
+			else
+				cflags = req->cqe.flags | (cflags & CQE_F_MASK);
+		}
 		if (sr->mshot_len && sel->val >= sr->mshot_len)
 			sr->flags |= IORING_RECV_MSHOT_CAP;
 		/* bundle with no more immediate buffers, we're done */
@@ -907,9 +911,12 @@ static inline bool io_recv_finish(struct io_kiocb *req,
 			goto finish;
 		/*
 		 * If more is available AND it was a full transfer, retry and
-		 * append to this one
+		 * append to this one. Only do so while the ring buffer list is
+		 * still held under the current uring_lock; after a partial
+		 * retry or unlocked selection, a new selection may not be
+		 * contiguous.
 		 */
-		if (!(sr->flags & IORING_RECV_NO_RETRY) &&
+		if (sel->buf_list && !(sr->flags & IORING_RECV_NO_RETRY) &&
 		    kmsg->msg.msg_inq > 1 && this_ret > 0 &&
 		    !iov_iter_count(&kmsg->msg.msg_iter)) {
 			req->cqe.flags = cflags & ~CQE_F_MASK;
@@ -1284,8 +1291,14 @@ int io_recv(struct io_kiocb *req, unsigned int issue_flags)
 	ret = sock_recvmsg(sock, &kmsg->msg, flags);
 	if (ret < min_ret) {
 		if (ret == -EAGAIN && force_nonblock) {
-			io_kbuf_recycle(req, sel.buf_list, issue_flags);
-			return IOU_RETRY;
+			if (!io_kbuf_recycle(req, sel.buf_list, issue_flags) ||
+			    !(sr->flags & IORING_RECV_RETRY))
+				return IOU_RETRY;
+			kmsg->msg.msg_inq = 0;
+			mshot_finished = false;
+			consumed = 0;
+			sel.val = sr->done_io;
+			goto finish;
 		}
 		if (ret > 0 && io_net_retry(sock, flags) &&
 		    io_net_kbuf_can_retry(req, sel.buf_list, kmsg)) {
@@ -1322,6 +1335,7 @@ int io_recv(struct io_kiocb *req, unsigned int issue_flags)
 		io_kbuf_recycle(req, sel.buf_list, issue_flags);
 
 	sel.val = ret;
+finish:
 	if (!io_recv_finish(req, kmsg, &sel, mshot_finished, issue_flags, consumed))
 		goto retry_multishot;
 

---
base-commit: b24e8943f90105a06677ab3c187ee8f93a4f2183
change-id: 20261215-gx7q-bundle-recv-contig-9b18fb6e3f3c

Best regards,
--  
Tomás Senart <ts@perfloop.ai>

