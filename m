From: David Zhuang <i@dz.ax>
Date: Mon, 28 Dec 2026 23:25:53 -0700
Subject: [PATCH 2/2] io_uring/net: fix MSG_WAITALL retry of receives with
 MSG_TRUNC
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261228-iouring-waitall-v1-2-102f3c6ab40c@dz.ax>
References: <20261228-iouring-waitall-v1-0-102f3c6ab40c@dz.ax>
In-Reply-To: <20261228-iouring-waitall-v1-0-102f3c6ab40c@dz.ax>
To: Jens Axboe <axboe@kernel.dk>
Cc: io-uring@vger.kernel.org, David Zhuang <i@dz.ax>, 
 stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798525566; l=3043; i=i@dz.ax;
 s=20261229; h=from:subject:message-id;
 bh=c5lXiMTQkzOhW25LUu7Q67Ruwry8RDsifF+v+hbzYdc=;
 b=2lfrSYWJNAVDEIR43hHBgPoJiuLdytUmDTjqPzAwwxYMgxdWFoEhapU1HpK72klIRadeV6i+R
 ndF20u/Ts4TDsBMfMUyi0EyKLeU1KRejo8/G1AmQoneRGLVziAuB8WU
X-Developer-Key: i=i@dz.ax; a=ed25519;
 pk=TtanTREq5cWOG+6e8sZXtulzH2BkVckrxTxQ7i9Wna4=
X-Endpoint-Received: by B4 Relay for i@dz.ax/20261229 with auth_id=2033
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

With MSG_TRUNC, TCP and MPTCP discard the data instead of copying it and
don't advance the iterator. If such a receive also has MSG_WAITALL set and
comes up short, the retry uses the iterator as it is and asks for the full
length again, not just for the missing bytes. It discards data beyond the
requested length, and if there isn't enough of that, the request doesn't
complete.

With 4 bytes queued, 6 more sent 50 ms later and a length of 8:

  recv(2)               returns 8, 2 bytes left in the socket
  IORING_OP_RECV        doesn't complete, 0 bytes left in the socket

Advance the iterator before the retry if the protocol didn't. This doesn't
change receives that copy the data, as the iterator is then already where
it should be. AF_UNIX and AF_VSOCK stream sockets do that even with
MSG_TRUNC.

IORING_OP_RECVMSG has had this problem since the retry was added.
IORING_OP_RECV got it when it began to keep the iterator across retries.
Before that, each retry set it up again with the remaining length.

No application is known to be affected.

The problem was found with the help of AI coding assistants (Claude Code
among them), which also wrote the reproducer, this patch and the
changelog, and tested it.

Fixes: 7ba89d2af17a ("io_uring: ensure recv and recvmsg handle MSG_WAITALL correctly")
Fixes: 4a3223f7bfda ("io_uring/net: switch io_recv() to using io_async_msghdr")
Cc: stable@vger.kernel.org
Signed-off-by: David Zhuang <i@dz.ax>
---
 io_uring/net.c | 15 +++++++++++++++
 1 file changed, 15 insertions(+)

diff --git a/io_uring/net.c b/io_uring/net.c
index f3a72b635..0474471bf 100644
--- a/io_uring/net.c
+++ b/io_uring/net.c
@@ -176,6 +176,19 @@ static bool io_net_recv_retry(struct socket *sock, int flags)
 	return sock->type == SOCK_STREAM || sock->sk->sk_family == AF_ALG;
 }
 
+/*
+ * With MSG_TRUNC, protocols like TCP discard the data rather than copy it, and
+ * leave the iter where it was. Advance it for them, so that a retry asks only
+ * for the bytes that are still missing.
+ */
+static void io_net_recv_advance(struct io_async_msghdr *kmsg, size_t missing)
+{
+	size_t count = iov_iter_count(&kmsg->msg.msg_iter);
+
+	if (count > missing)
+		iov_iter_advance(&kmsg->msg.msg_iter, count - missing);
+}
+
 static void io_netmsg_iovec_free(struct io_async_msghdr *kmsg)
 {
 	if (kmsg->vec.iovec)
@@ -1192,6 +1205,7 @@ int io_recvmsg(struct io_kiocb *req, unsigned int issue_flags)
 			sr->done_io += ret;
 			/* msg_name and msg_namelen are filled in, leave them */
 			kmsg->uaddr = NULL;
+			io_net_recv_advance(kmsg, min_ret - ret);
 			return io_net_kbuf_recyle(req, sel.buf_list, kmsg, ret);
 		}
 		if (ret == -ERESTARTSYS)
@@ -1365,6 +1379,7 @@ int io_recv(struct io_kiocb *req, unsigned int issue_flags)
 			sr->len -= ret;
 			sr->buf += ret;
 			sr->done_io += ret;
+			io_net_recv_advance(kmsg, min_ret - ret);
 			return io_net_kbuf_recyle(req, sel.buf_list, kmsg, ret);
 		}
 		if (ret == -ERESTARTSYS)

-- 
2.47.3

