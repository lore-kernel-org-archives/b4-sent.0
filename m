From: Samridh <samridh@modal.com>
Date: Thu, 17 Dec 2026 23:37:05 -0500
Subject: [PATCH v2] io_uring/net: don't retry MSG_WAITALL receives on
 SOCK_SEQPACKET
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-samridh-seqpacket-waitall-v2-1-8b677b928ef8@modal.com>
X-B4-Tracking: v=1; b=H4sIAHC4JGsC/32NwQ6CMBBEf4X0bA3tAYon/8NwWLaLrILFtqKG8
 O8WjFfn9pKZebMI5JmCOGSz8DRxYHdLoHeZwA5uZ5JsEwud60LpvJQBBs+2k4HuI+CVonwCR+h
 7qWzVGESNiEak/eip5df2faq/HB7NhTCuh2uj4xCdf2/ySa29n8f88UxKKlm0JZgqT7HFcXAW+
 j26QdTLsnwAV2qL19QAAAA=
X-Change-ID: 20261207-samridh-seqpacket-waitall-1d9b8cc2ccc8
To: Jens Axboe <axboe@kernel.dk>
Cc: io-uring@vger.kernel.org, Pavel Begunkov <asml.silence@gmail.com>, 
 Gabriel Krisman Bertazi <krisman@suse.de>, 
 Stefan Metzmacher <metze@samba.org>, stable@vger.kernel.org, 
 Samridh <samridh@modal.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797568632; l=3639;
 i=samridh@modal.com; s=20261208; h=from:subject:message-id;
 bh=hi2X/PmTOkPcSRlwqX+0gx4vcK3j+rRudur6V+nygGI=;
 b=Xas5lTP/s8YsCmq1YjBOyBNj5BiZubifIj8sRnCzUE/NztuEQFGt3lrhYjV9Sjyhuc0Unr6ES
 im5RAVsTHoKAzwksf1mKrGK0QHmhRAIcKTCGtx3CbVr/gice5MuREVs
X-Developer-Key: i=samridh@modal.com; a=ed25519;
 pk=I3ItLRmIPxYynrapgTe5NRG+jJC28D50c6S+4At2r4I=
X-Endpoint-Received: by B4 Relay for samridh@modal.com/20261208 with auth_id=1789
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

io_net_retry() lets io_recv() and io_recvmsg() retry a short MSG_WAITALL
receive on SOCK_SEQPACKET as well as SOCK_STREAM. On a SOCK_SEQPACKET
socket with records a short receive is a whole record, and recvmsg(2)
returns it even with MSG_WAITALL. The retry appends the next record to
the buffer instead.

With records of 50 and 100 bytes queued on an AF_UNIX SOCK_SEQPACKET
socket and a 120 byte buffer, recvmsg(2) returns 50, while
IORING_OP_RECVMSG returns 120 and drops the last 30 bytes of the second
record. If the second record is 70 bytes it fills the buffer, and a
linked request runs although a short MSG_WAITALL receive fails links.
With one record queued, the request waits for another record or EOF.

Only retry short receives on SOCK_STREAM and AF_ALG. AF_ALG sockets are
SOCK_SEQPACKET but have no records. An skcipher or aead recv(2) waits for
the rest of the data, and io_uring needs the retry to do the same.

Sends keep using io_net_retry(): kcm_sendmsg() can return a short count
for a SOCK_SEQPACKET message and continue it on the next call.

I wrote this patch with help from an AI coding assistant (Claude Code),
then reviewed and tested it.

Fixes: 7ba89d2af17a ("io_uring: ensure recv and recvmsg handle MSG_WAITALL correctly")
Cc: stable@vger.kernel.org
Signed-off-by: Samridh <samridh@modal.com>
---
Changes in v2:
- Keep the retry for AF_ALG. Its sockets are SOCK_SEQPACKET but have no
  records (from the review of v1).
- The commit message and comment no longer say that every SOCK_SEQPACKET
  receive is one record.
- Link to v1: https://patch.msgid.link/20261208-samridh-seqpacket-waitall-v1-1-6f7a890000d6@modal.com

Tested on arm64 and x86_64 with KASAN and lockdep. With v2 AF_ALG
skcipher and aead receives return the same as recv(2).
---
 io_uring/net.c | 16 ++++++++++++++--
 1 file changed, 14 insertions(+), 2 deletions(-)

diff --git a/io_uring/net.c b/io_uring/net.c
index b0d508b772ce..64bc3505ae04 100644
--- a/io_uring/net.c
+++ b/io_uring/net.c
@@ -159,6 +159,18 @@ static bool io_net_retry(struct socket *sock, int flags)
 	return sock->type == SOCK_STREAM || sock->type == SOCK_SEQPACKET;
 }
 
+/*
+ * A short SOCK_SEQPACKET receive is a whole record. Retrying it would append
+ * the next record. AF_ALG is SOCK_SEQPACKET without records and relies on
+ * the retry, so leave it as it was.
+ */
+static bool io_net_recv_retry(struct socket *sock, int flags)
+{
+	if (!(flags & MSG_WAITALL))
+		return false;
+	return sock->type == SOCK_STREAM || sock->sk->sk_family == AF_ALG;
+}
+
 static void io_netmsg_iovec_free(struct io_async_msghdr *kmsg)
 {
 	if (kmsg->vec.iovec)
@@ -1121,7 +1133,7 @@ int io_recvmsg(struct io_kiocb *req, unsigned int issue_flags)
 			io_kbuf_recycle(req, sel.buf_list, issue_flags);
 			return IOU_RETRY;
 		}
-		if (ret > 0 && io_net_retry(sock, flags) &&
+		if (ret > 0 && io_net_recv_retry(sock, flags) &&
 		    io_net_kbuf_can_retry(req, sel.buf_list, kmsg)) {
 			sr->done_io += ret;
 			/* msg_name and msg_namelen are filled in, leave them */
@@ -1287,7 +1299,7 @@ int io_recv(struct io_kiocb *req, unsigned int issue_flags)
 			io_kbuf_recycle(req, sel.buf_list, issue_flags);
 			return IOU_RETRY;
 		}
-		if (ret > 0 && io_net_retry(sock, flags) &&
+		if (ret > 0 && io_net_recv_retry(sock, flags) &&
 		    io_net_kbuf_can_retry(req, sel.buf_list, kmsg)) {
 			sr->len -= ret;
 			sr->buf += ret;

---
base-commit: d14d00a5fea1ee2540be6a2238314b7ba1e41f86
change-id: 20261207-samridh-seqpacket-waitall-1d9b8cc2ccc8

Best regards,
--  
Samridh <samridh@modal.com>

