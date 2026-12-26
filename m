From: Bin Luo <luob87709@gmail.com>
Date: Sat, 26 Dec 2026 17:31:37 +0800
Subject: [PATCH] nvmet-tcp: cancel pending TLS handshakes on teardown
To: Christoph Hellwig <hch@lst.de>, Sagi Grimberg <sagi@grimberg.me>, 
 Chaitanya Kulkarni <kch@nvidia.com>
Cc: Hannes Reinecke <hare@suse.de>, Keith Busch <kbusch@kernel.org>, 
 linux-nvme@lists.infradead.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org
Message-ID: <179828163914.381.11061473304877328202.nvmet-tcp-tls-teardown-v1@b4>
X-Mailer: b4 0.16.0
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798281639; l=5439;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=ei4cCU5iHlvHETY3UxhHDdwDj8+Q3HgFYqYo9b/R1Eg=;
 b=EHYwrenRwmQwd6s9hah8p5MbaRhfHSI8rVZ8xv9thuhdjBLWMHPB5afKj7m1aBRDl+yT0+/c0
 jOVxNIGCFd4C2SyoriwO8r9oYr8+v52hw7CwZHkSBEj2XSVdJGgAqPr
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Queues waiting for a TLS handshake in NVMET_TCP_Q_TLS_HANDSHAKE do not
have nvmet_tcp_state_change() installed on their socket and hold an
extra queue reference for nvmet_tcp_tls_handshake_done() along with a
delayed timeout work (tls_handshake_tmo_work) queued on nvmet_wq.

Both nvmet_tcp_destroy_port_queues() and nvmet_tcp_exit() only call
kernel_sock_shutdown(queue->sock, SHUT_RDWR), which neither triggers
queue release nor cancels the pending handshake or its delayed timeout
work.  In nvmet_tcp_exit(), flush_workqueue(nvmet_wq) does not flush
unexpired delayed work or wait for an in-flight handshake completion
callback, allowing nvmet_tcp to unload while tls_handshake_tmo_work
still points into unloaded module memory and faults when the timer
expires.

In addition, nvmet_tcp_schedule_release_queue() ignores the return
value of tls_handshake_cancel(): when cancellation succeeds, the extra
handshake reference is leaked; when cancellation loses the race with
nvmet_tcp_tls_handshake_done(), changing the state to
NVMET_TCP_Q_DISCONNECTING trips WARN_ON() and leaks the queue.

Cancel pending TLS handshakes on queue shutdown, drop the handshake
reference only when tls_handshake_cancel() succeeds (leaving release
to the completion callback otherwise), and wait for nvmet_tcp_queue_list
to drain before flushing nvmet_wq and destroying module resources in
nvmet_tcp_exit().

Fixes: 675b453e0241 ("nvmet-tcp: enable TLS handshake upcall")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
 drivers/nvme/target/tcp.c | 58 ++++++++++++++++++++++++++++++++++++---
 1 file changed, 54 insertions(+), 4 deletions(-)

diff --git a/drivers/nvme/target/tcp.c b/drivers/nvme/target/tcp.c
index d8c59ca..a06e056 100644
--- a/drivers/nvme/target/tcp.c
+++ b/drivers/nvme/target/tcp.c
@@ -246,6 +246,7 @@ struct nvmet_tcp_port {
 static DEFINE_IDA(nvmet_tcp_queue_ida);
 static LIST_HEAD(nvmet_tcp_queue_list);
 static DEFINE_MUTEX(nvmet_tcp_queue_mutex);
+static DECLARE_WAIT_QUEUE_HEAD(nvmet_tcp_queue_wq);
 
 static struct workqueue_struct *nvmet_tcp_wq;
 static const struct nvmet_fabrics_ops nvmet_tcp_ops;
@@ -1484,16 +1485,52 @@ static void nvmet_tcp_release_queue(struct kref *kref)
 
 static void nvmet_tcp_schedule_release_queue(struct nvmet_tcp_queue *queue)
 {
+	bool handshake_canceled = false;
+
 	spin_lock_bh(&queue->state_lock);
 	if (queue->state == NVMET_TCP_Q_TLS_HANDSHAKE) {
-		/* Socket closed during handshake */
-		tls_handshake_cancel(queue->sock->sk);
+		/*
+		 * Socket closed during handshake. If cancellation loses the
+		 * race with nvmet_tcp_tls_handshake_done(), leave state and
+		 * release handling to the completion callback.
+		 */
+		if (!tls_handshake_cancel(queue->sock->sk)) {
+			spin_unlock_bh(&queue->state_lock);
+			return;
+		}
+		handshake_canceled = true;
 	}
 	if (queue->state != NVMET_TCP_Q_DISCONNECTING) {
 		queue->state = NVMET_TCP_Q_DISCONNECTING;
 		kref_put(&queue->kref, nvmet_tcp_release_queue);
 	}
 	spin_unlock_bh(&queue->state_lock);
+
+	if (handshake_canceled)
+		kref_put(&queue->kref, nvmet_tcp_release_queue);
+}
+
+static void nvmet_tcp_cancel_tls_handshake(struct nvmet_tcp_queue *queue)
+{
+	bool canceled = false;
+
+	spin_lock_bh(&queue->state_lock);
+	if (queue->state == NVMET_TCP_Q_TLS_HANDSHAKE &&
+	    tls_handshake_cancel(queue->sock->sk)) {
+		queue->state = NVMET_TCP_Q_DISCONNECTING;
+		kref_put(&queue->kref, nvmet_tcp_release_queue);
+		canceled = true;
+	}
+	spin_unlock_bh(&queue->state_lock);
+
+	if (canceled)
+		kref_put(&queue->kref, nvmet_tcp_release_queue);
+}
+
+static void nvmet_tcp_shutdown_queue(struct nvmet_tcp_queue *queue)
+{
+	kernel_sock_shutdown(queue->sock, SHUT_RDWR);
+	nvmet_tcp_cancel_tls_handshake(queue);
 }
 
 static inline void nvmet_tcp_arm_queue_deadline(struct nvmet_tcp_queue *queue)
@@ -1692,6 +1729,8 @@ static void nvmet_tcp_release_queue_work(struct work_struct *w)
 
 	mutex_lock(&nvmet_tcp_queue_mutex);
 	list_del_init(&queue->queue_list);
+	if (list_empty(&nvmet_tcp_queue_list))
+		wake_up(&nvmet_tcp_queue_wq);
 	mutex_unlock(&nvmet_tcp_queue_mutex);
 
 	nvmet_tcp_restore_socket_callbacks(queue);
@@ -2228,7 +2267,7 @@ static void nvmet_tcp_destroy_port_queues(struct nvmet_tcp_port *port)
 	mutex_lock(&nvmet_tcp_queue_mutex);
 	list_for_each_entry(queue, &nvmet_tcp_queue_list, queue_list)
 		if (queue->port == port)
-			kernel_sock_shutdown(queue->sock, SHUT_RDWR);
+			nvmet_tcp_shutdown_queue(queue);
 	mutex_unlock(&nvmet_tcp_queue_mutex);
 }
 
@@ -2360,6 +2399,16 @@ err:
 	return ret;
 }
 
+static bool nvmet_tcp_queue_list_empty(void)
+{
+	bool empty;
+
+	mutex_lock(&nvmet_tcp_queue_mutex);
+	empty = list_empty(&nvmet_tcp_queue_list);
+	mutex_unlock(&nvmet_tcp_queue_mutex);
+	return empty;
+}
+
 static void __exit nvmet_tcp_exit(void)
 {
 	struct nvmet_tcp_queue *queue;
@@ -2369,8 +2418,9 @@ static void __exit nvmet_tcp_exit(void)
 	flush_workqueue(nvmet_wq);
 	mutex_lock(&nvmet_tcp_queue_mutex);
 	list_for_each_entry(queue, &nvmet_tcp_queue_list, queue_list)
-		kernel_sock_shutdown(queue->sock, SHUT_RDWR);
+		nvmet_tcp_shutdown_queue(queue);
 	mutex_unlock(&nvmet_tcp_queue_mutex);
+	wait_event(nvmet_tcp_queue_wq, nvmet_tcp_queue_list_empty());
 	flush_workqueue(nvmet_wq);
 
 	destroy_workqueue(nvmet_tcp_wq);

