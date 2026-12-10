From: Bin Luo <luob87709@gmail.com>
To: Christoph Hellwig <hch@lst.de>, Sagi Grimberg <sagi@grimberg.me>, 
 Chaitanya Kulkarni <kch@nvidia.com>
Cc: Keith Busch <kbusch@kernel.org>, Hannes Reinecke <hare@suse.de>, 
 linux-nvme@lists.infradead.org, linux-kernel@vger.kernel.org
Subject: [PATCH] nvmet: serialize ctrl->sqs access to fix UAF in debugfs
Date: Thu, 10 Dec 2026 15:35:33 +0800
Message-ID: <20261210073533.497-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796888133; l=7892;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=a9jWucihYL3rbTOkzhHf4t0Mmb824iN7BLGIui0Xbp4=;
 b=hBO1OYII8K3ichuRNVyrgKfMlnUnV7u+6jOXm5udODW/Qbe+nT+VNaGbwAT5Sipcy7BmVIVC+
 IxaGsaoDFumBYRFSLppVy8voFCGmkQLbwXCNMP5BjRnTLAedFkQn8E4
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

Reading a controller's debugfs host_traddr or tls_key file accesses
ctrl->sqs[0] without any locking or queue lifetime protection:

  nvmet_ctrl_host_traddr_show()
    nvmet_ctrl_host_traddr()           /* checks !ctrl->sqs[0] unlocked */
      nvmet_tcp_host_port_addr()       /* re-reads ctrl->sqs[0] */
        snprintf(..., &queue->sockaddr_peer)

Concurrently, when the admin queue disconnects while an I/O queue keeps
the controller (and its debugfs directory) alive,
nvmet_tcp_release_queue_work() calls nvmet_sq_put_tls_key(),
nvmet_sq_destroy() (which clears ctrl->sqs[0] = NULL), and kfree(queue).
This leads to a KASAN slab-use-after-free (or NULL pointer dereference if
ctrl->sqs[0] becomes NULL between the check and the transport callback):

  BUG: KASAN: slab-use-after-free in ip4_string+0x360/0x410
  Read of size 1 at addr ffff8880022033bf by task test_nvmet_debu/112
   ip4_string+0x360/0x410
   ip4_addr_string_sa+0x20a/0x610
   ip_addr_string+0x593/0x6e0
   vsnprintf+0x49d/0x12b0
   snprintf+0xaa/0xe0
   nvmet_tcp_host_port_addr+0x8d/0xf0
   nvmet_ctrl_host_traddr_show+0xbb/0x170

The same race affects nvmet_rdma_host_port_addr(), nvmet_fc_host_traddr(),
and nvmet_ctrl_tls_key_show(), and nvmet_install_queue() checks and
updates ctrl->sqs[qid] / ctrl->cqs[qid] without holding ctrl->lock.

Fix this by:
- Serializing ctrl->sqs[] / ctrl->cqs[] updates in nvmet_install_queue(),
  nvmet_sq_destroy(), and nvmet_cq_destroy() under ctrl->lock (clearing
  the slot only if it still points to the queue being destroyed, and
  releasing ctrl->lock before nvmet_ctrl_put()).
- Holding ctrl->lock in nvmet_ctrl_host_traddr() across the ctrl->sqs[0]
  check and transport host_traddr callback, and in
  nvmet_ctrl_tls_key_show() across nvmet_queue_tls_keyid(ctrl->sqs[0]).
- Releasing the TLS key in nvmet_tcp_release_queue_work() after
  nvmet_sq_destroy() has unpublished ctrl->sqs[0].

Fixes: 7e5c3de3f2f2 ("nvmet: add 'host_traddr' callback for debugfs")
Fixes: 316dabe6089f ("nvmet: add tls_concat and tls_key debugfs entries")
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
 drivers/nvme/target/core.c        | 22 +++++++++++++++++-----
 drivers/nvme/target/debugfs.c     |  6 +++++-
 drivers/nvme/target/fabrics-cmd.c | 22 +++++++++++++++-------
 drivers/nvme/target/tcp.c         |  2 +-
 4 files changed, 38 insertions(+), 14 deletions(-)

diff --git a/drivers/nvme/target/core.c b/drivers/nvme/target/core.c
index e31d65228c11..b9a0dcb102dc 100644
--- a/drivers/nvme/target/core.c
+++ b/drivers/nvme/target/core.c
@@ -871,8 +871,11 @@ void nvmet_cq_destroy(struct nvmet_cq *cq)
 	struct nvmet_ctrl *ctrl = cq->ctrl;
 
 	if (ctrl) {
-		ctrl->cqs[cq->qid] = NULL;
-		nvmet_ctrl_put(cq->ctrl);
+		mutex_lock(&ctrl->lock);
+		if (ctrl->cqs[cq->qid] == cq)
+			ctrl->cqs[cq->qid] = NULL;
+		mutex_unlock(&ctrl->lock);
+		nvmet_ctrl_put(ctrl);
 		cq->ctrl = NULL;
 	}
 }
@@ -1021,7 +1024,10 @@ void nvmet_sq_destroy(struct nvmet_sq *sq)
 		 * controller teardown as a result of a keep-alive expiration.
 		 */
 		ctrl->reset_tbkas = true;
-		sq->ctrl->sqs[sq->qid] = NULL;
+		mutex_lock(&ctrl->lock);
+		if (ctrl->sqs[sq->qid] == sq)
+			ctrl->sqs[sq->qid] = NULL;
+		mutex_unlock(&ctrl->lock);
 		nvmet_ctrl_put(ctrl);
 		sq->ctrl = NULL; /* allows reusing the queue later */
 	}
@@ -1833,12 +1839,18 @@ EXPORT_SYMBOL_GPL(nvmet_ctrl_fatal_error);
 ssize_t nvmet_ctrl_host_traddr(struct nvmet_ctrl *ctrl,
 		char *traddr, size_t traddr_len)
 {
+	ssize_t ret;
+
 	if (!ctrl->ops->host_traddr)
 		return -EOPNOTSUPP;
+	mutex_lock(&ctrl->lock);
 	/* They all take the address from the admin queue */
 	if (!ctrl->sqs[0])
-		return -ENOTCONN;
-	return ctrl->ops->host_traddr(ctrl, traddr, traddr_len);
+		ret = -ENOTCONN;
+	else
+		ret = ctrl->ops->host_traddr(ctrl, traddr, traddr_len);
+	mutex_unlock(&ctrl->lock);
+	return ret;
 }
 
 static struct nvmet_subsys *nvmet_find_get_subsys(struct nvmet_port *port,
diff --git a/drivers/nvme/target/debugfs.c b/drivers/nvme/target/debugfs.c
index 905a08c63669..1dc032c3062f 100644
--- a/drivers/nvme/target/debugfs.c
+++ b/drivers/nvme/target/debugfs.c
@@ -137,7 +137,11 @@ NVMET_DEBUGFS_ATTR(nvmet_ctrl_host_traddr);
 static int nvmet_ctrl_tls_key_show(struct seq_file *m, void *p)
 {
 	struct nvmet_ctrl *ctrl = m->private;
-	key_serial_t keyid = nvmet_queue_tls_keyid(ctrl->sqs[0]);
+	key_serial_t keyid;
+
+	mutex_lock(&ctrl->lock);
+	keyid = nvmet_queue_tls_keyid(ctrl->sqs[0]);
+	mutex_unlock(&ctrl->lock);
 
 	seq_printf(m, "%08x\n", keyid);
 	return 0;
diff --git a/drivers/nvme/target/fabrics-cmd.c b/drivers/nvme/target/fabrics-cmd.c
index 35d8c2abfcaf..3ce7ca841e0d 100644
--- a/drivers/nvme/target/fabrics-cmd.c
+++ b/drivers/nvme/target/fabrics-cmd.c
@@ -189,12 +189,6 @@ static u16 nvmet_install_queue(struct nvmet_ctrl *ctrl, struct nvmet_req *req)
 		return NVME_SC_CONNECT_INVALID_PARAM | NVME_STATUS_DNR;
 	}
 
-	if (ctrl->sqs[qid] != NULL) {
-		pr_warn("qid %u has already been created\n", qid);
-		req->error_loc = offsetof(struct nvmf_connect_command, qid);
-		return NVME_SC_CMD_SEQ_ERROR | NVME_STATUS_DNR;
-	}
-
 	/* for fabrics, this value applies to only the I/O Submission Queues */
 	if (qid && sqsize > mqes) {
 		pr_warn("sqsize %u is larger than MQES supported %u cntlid %d\n",
@@ -204,8 +198,17 @@ static u16 nvmet_install_queue(struct nvmet_ctrl *ctrl, struct nvmet_req *req)
 		return NVME_SC_CONNECT_INVALID_PARAM | NVME_STATUS_DNR;
 	}
 
+	mutex_lock(&ctrl->lock);
+	if (ctrl->sqs[qid] || ctrl->cqs[qid]) {
+		mutex_unlock(&ctrl->lock);
+		pr_warn("qid %u has already been created\n", qid);
+		req->error_loc = offsetof(struct nvmf_connect_command, qid);
+		return NVME_SC_CMD_SEQ_ERROR | NVME_STATUS_DNR;
+	}
+
 	old = cmpxchg(&req->sq->ctrl, NULL, ctrl);
 	if (old) {
+		mutex_unlock(&ctrl->lock);
 		pr_warn("queue already connected!\n");
 		req->error_loc = offsetof(struct nvmf_connect_command, opcode);
 		return NVME_SC_CONNECT_CTRL_BUSY | NVME_STATUS_DNR;
@@ -214,6 +217,7 @@ static u16 nvmet_install_queue(struct nvmet_ctrl *ctrl, struct nvmet_req *req)
 	kref_get(&ctrl->ref);
 	old = cmpxchg(&req->cq->ctrl, NULL, ctrl);
 	if (old) {
+		mutex_unlock(&ctrl->lock);
 		pr_warn("queue already connected!\n");
 		req->error_loc = offsetof(struct nvmf_connect_command, opcode);
 		req->sq->ctrl = NULL;
@@ -224,6 +228,7 @@ static u16 nvmet_install_queue(struct nvmet_ctrl *ctrl, struct nvmet_req *req)
 	/* note: convert queue size from 0's-based value to 1's-based value */
 	nvmet_cq_setup(ctrl, req->cq, qid, sqsize + 1);
 	nvmet_sq_setup(ctrl, req->sq, qid, sqsize + 1);
+	mutex_unlock(&ctrl->lock);
 
 	if (c->cattr & NVME_CONNECT_DISABLE_SQFLOW) {
 		req->sq->sqhd_disabled = true;
@@ -235,7 +240,10 @@ static u16 nvmet_install_queue(struct nvmet_ctrl *ctrl, struct nvmet_req *req)
 		if (ret) {
 			pr_err("failed to install queue %d cntlid %d ret %x\n",
 				qid, ctrl->cntlid, ret);
-			ctrl->sqs[qid] = NULL;
+			mutex_lock(&ctrl->lock);
+			if (ctrl->sqs[qid] == req->sq)
+				ctrl->sqs[qid] = NULL;
+			mutex_unlock(&ctrl->lock);
 			goto err;
 		}
 	}
diff --git a/drivers/nvme/target/tcp.c b/drivers/nvme/target/tcp.c
index cfc0e462d81f..6b09f68f1c47 100644
--- a/drivers/nvme/target/tcp.c
+++ b/drivers/nvme/target/tcp.c
@@ -1684,9 +1684,9 @@ static void nvmet_tcp_release_queue_work(struct work_struct *w)
 	/* stop accepting incoming data */
 	queue->rcv_state = NVMET_TCP_RECV_ERR;
 
-	nvmet_sq_put_tls_key(&queue->nvme_sq);
 	nvmet_tcp_uninit_data_in_cmds(queue);
 	nvmet_sq_destroy(&queue->nvme_sq);
+	nvmet_sq_put_tls_key(&queue->nvme_sq);
 	nvmet_cq_put(&queue->nvme_cq);
 	cancel_work_sync(&queue->io_work);
 	nvmet_tcp_free_cmd_data_in_buffers(queue);
-- 
2.43.0


