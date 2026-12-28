From: Bin Luo <luob87709@gmail.com>
Date: Mon, 28 Dec 2026 20:51:36 +0800
Subject: [PATCH] dlm: serialize listen socket data_ready callback with
 sk_callback_lock
To: Alexander Aring <aahringo@redhat.com>, 
 David Teigland <teigland@redhat.com>
Cc: gfs2@lists.linux.dev, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org
Message-ID: <179846272443.393.13221224933193364149.dlm-lowcomms-listen-callback-lock-v1@b4>
X-Mailer: b4 0.16.0
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798462724; l=3704;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=O3GVobR8X6Lhg50N2oz0VUKdnI/gh/Gf/Ss47pmVzaE=;
 b=gvlb11hD340FqrP3aaKXS0aoXXTLvdoUcM5QVD9T2KUjZZqKNGFpmvjXYtl4eoY7hyzxY5xXy
 Atutuqc+mrwAf42Y8+m+0aYikyNRidhU7gspXCX8pL68NsRLb6V46qW
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

dlm_lowcomms_shutdown() restores listen_con.sock->sk->sk_data_ready
while holding only lock_sock(listen_con.sock->sk), then calls
cancel_work_sync(&listen_con.rwork) and dlm_close_sock(&listen_con.sock).

However, lowcomms_listen_data_ready() can still run concurrently and
re-queue listen_con.rwork after cancel_work_sync() in two ways:
- tcp_child_process() invokes parent->sk_data_ready(parent) without
  holding lock_sock(parent), so lock_sock() in dlm_lowcomms_shutdown()
  does not serialize against it.
- Accepted child sockets inherit sk_data_ready = lowcomms_listen_data_ready
  via sk_clone_lock(); incoming data on an unaccepted or rejected child
  socket invokes lowcomms_listen_data_ready() without checking
  sk->sk_state == TCP_LISTEN.

When listen_con.rwork is re-queued during dlm_close_sock() or
work_stop(), process_listen_recv_socket() calls kernel_accept() on a
closing listen_con.sock whose sk has already been cleared (or
lowcomms_listen_data_ready() queues work on a destroyed io_workqueue):

  KASAN: null-ptr-deref in range [0x0000000000000398-0x000000000000039f]
  Workqueue: dlm_io process_listen_recv_socket
  RIP: 0010:kernel_accept+0xd9/0x340
  Call Trace:
   accept_from_sock+0x98/0x12c0
   process_listen_recv_socket+0x13/0x40
   process_one_work+0x917/0x1c40

Protect installation and restoration of listen_con.sock->sk->sk_data_ready
with write_lock_bh(&sk->sk_callback_lock) and WRITE_ONCE(), and take
read_lock_bh(&sk->sk_callback_lock) in lowcomms_listen_data_ready(),
queueing listen_con.rwork only when sk->sk_data_ready is still
lowcomms_listen_data_ready and sk->sk_state == TCP_LISTEN.

Fixes: 92c446053814 ("fs: dlm: replace use of socket sk_callback_lock with sock_lock")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
 fs/dlm/lowcomms.c | 15 ++++++++++++---
 1 file changed, 12 insertions(+), 3 deletions(-)

diff --git a/fs/dlm/lowcomms.c b/fs/dlm/lowcomms.c
index 3929b16..837d9fb 100644
--- a/fs/dlm/lowcomms.c
+++ b/fs/dlm/lowcomms.c
@@ -542,7 +542,11 @@ static void lowcomms_listen_data_ready(struct sock *sk)
 {
 	trace_sk_data_ready(sk);
 
-	queue_work(io_workqueue, &listen_con.rwork);
+	read_lock_bh(&sk->sk_callback_lock);
+	if (sk->sk_data_ready == lowcomms_listen_data_ready &&
+	    READ_ONCE(sk->sk_state) == TCP_LISTEN)
+		queue_work(io_workqueue, &listen_con.rwork);
+	read_unlock_bh(&sk->sk_callback_lock);
 }
 
 int dlm_lowcomms_connect_node(int nodeid)
@@ -1721,7 +1725,10 @@ void dlm_lowcomms_shutdown(void)
 
 	/* stop lowcomms_listen_data_ready calls */
 	lock_sock(listen_con.sock->sk);
-	listen_con.sock->sk->sk_data_ready = listen_sock.sk_data_ready;
+	write_lock_bh(&listen_con.sock->sk->sk_callback_lock);
+	WRITE_ONCE(listen_con.sock->sk->sk_data_ready,
+		   listen_sock.sk_data_ready);
+	write_unlock_bh(&listen_con.sock->sk->sk_callback_lock);
 	release_sock(listen_con.sock->sk);
 
 	cancel_work_sync(&listen_con.rwork);
@@ -1778,6 +1785,7 @@ static int dlm_listen_for_all(void)
 		goto out;
 
 	lock_sock(sock->sk);
+	write_lock_bh(&sock->sk->sk_callback_lock);
 	listen_sock.sk_data_ready = sock->sk->sk_data_ready;
 	listen_sock.sk_write_space = sock->sk->sk_write_space;
 	listen_sock.sk_error_report = sock->sk->sk_error_report;
@@ -1787,7 +1795,8 @@ static int dlm_listen_for_all(void)
 
 	sock->sk->sk_allocation = GFP_NOFS;
 	sock->sk->sk_use_task_frag = false;
-	sock->sk->sk_data_ready = lowcomms_listen_data_ready;
+	WRITE_ONCE(sock->sk->sk_data_ready, lowcomms_listen_data_ready);
+	write_unlock_bh(&sock->sk->sk_callback_lock);
 	release_sock(sock->sk);
 
 	result = sock->ops->listen(sock, 128);

