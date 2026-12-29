From: David Zhuang <i@dz.ax>
Date: Mon, 28 Dec 2026 23:25:52 -0700
Subject: [PATCH 1/2] io_uring/net: don't retry MSG_WAITALL receives with
 MSG_PEEK
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261228-iouring-waitall-v1-1-102f3c6ab40c@dz.ax>
References: <20261228-iouring-waitall-v1-0-102f3c6ab40c@dz.ax>
In-Reply-To: <20261228-iouring-waitall-v1-0-102f3c6ab40c@dz.ax>
To: Jens Axboe <axboe@kernel.dk>
Cc: io-uring@vger.kernel.org, David Zhuang <i@dz.ax>, 
 stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798525566; l=2213; i=i@dz.ax;
 s=20261229; h=from:subject:message-id;
 bh=zfBYyvOjjhR5ga0TPhjEXaTmj+uTmJk9MRl9e+KnpBA=;
 b=1fKpg3shy9h2KcoqE02p1A6MZmhqE/7A75whrdbWLoo+eyWM2Rn0oWZ7IKhb+0MPZ563BHq/n
 xlVJzS1dbMCCbo59WR62+7qsJnDX9VWRoJXraGuVGQpwvUcoroxwBh9
X-Developer-Key: i=i@dz.ax; a=ed25519;
 pk=TtanTREq5cWOG+6e8sZXtulzH2BkVckrxTxQ7i9Wna4=
X-Endpoint-Received: by B4 Relay for i@dz.ax/20261229 with auth_id=2033
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If a MSG_WAITALL receive on a stream socket comes up short, io_recv() and
io_recvmsg() retry it to get the rest. With MSG_PEEK the data is still
queued, so the retry copies the same bytes again, right after the first
copy. The request then completes with data that was never sent.

With "AAAA" queued, "BBBB" sent 50 ms later and an 8 byte buffer:

  recv(2), TCP          8  AAAABBBB
  recv(2), AF_UNIX      4  AAAA
  IORING_OP_RECV        8  AAAAAAAA  (both)

If MSG_TRUNC is set as well, TCP copies nothing and doesn't advance the
iterator, so the retries keep adding up. An 8 byte receive returned 520.

Don't retry if MSG_PEEK is set. The request now returns what was queued,
and fails its links like any other short MSG_WAITALL receive. recv(2)
does the same on AF_UNIX, but on TCP it waits for the full length.

The exception is a socket with SO_PEEK_OFF set. There each peek continues
where the last one ended, so the retry works and is kept.

The problem was found with the help of AI coding assistants (Claude Code
among them), which also wrote the reproducer, this patch and the
changelog, and tested it.

Fixes: 7ba89d2af17a ("io_uring: ensure recv and recvmsg handle MSG_WAITALL correctly")
Cc: stable@vger.kernel.org
Signed-off-by: David Zhuang <i@dz.ax>
---
 io_uring/net.c | 5 +++++
 1 file changed, 5 insertions(+)

diff --git a/io_uring/net.c b/io_uring/net.c
index 5753d2727..f3a72b635 100644
--- a/io_uring/net.c
+++ b/io_uring/net.c
@@ -163,11 +163,16 @@ static bool io_net_retry(struct socket *sock, int flags)
  * A short SOCK_SEQPACKET receive is a whole record. Retrying it would append
  * the next record. AF_ALG is SOCK_SEQPACKET without records and relies on
  * the retry, so leave it as it was.
+ *
+ * A peek leaves the data queued. Unless SO_PEEK_OFF is set and moves the next
+ * peek forward, a retry would return the same data again.
  */
 static bool io_net_recv_retry(struct socket *sock, int flags)
 {
 	if (!(flags & MSG_WAITALL))
 		return false;
+	if ((flags & MSG_PEEK) && READ_ONCE(sock->sk->sk_peek_off) < 0)
+		return false;
 	return sock->type == SOCK_STREAM || sock->sk->sk_family == AF_ALG;
 }
 

-- 
2.47.3

