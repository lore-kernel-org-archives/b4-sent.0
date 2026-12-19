From: Sihyeon Park <me@7xz.dev>
Date: Sat, 19 Dec 2026 14:13:22 +0900
Subject: [PATCH v2] nvmet: tie I/O queues to the admin queue's
 authentication
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-nvmet-io-connect-fix-v2-1-bb5736bd1105@7xz.dev>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4WNQQ6CMBBFr0Jm7RinaAFX3sOwoO0os7AlLWlQw
 t2tXMDle8l/f4XEUTjBtVohcpYkwRdQhwrsOPgno7jCoE5Kk6IWfX7xjBLQBu/ZzviQBWttanK
 mM9R0UKZT5KL37L0vPEqaQ3zvL5l+9k8wExKqgU1bk2Z7vtya5XN0nKHftu0LC3AWNbYAAAA=
X-Change-ID: 20261218-nvmet-io-connect-fix-36b31db9b179
To: Hannes Reinecke <hare@suse.de>, Christoph Hellwig <hch@lst.de>, 
 Sagi Grimberg <sagi@grimberg.me>, Chaitanya Kulkarni <kch@nvidia.com>, 
 Keith Busch <kbusch@kernel.org>
Cc: Hannes Reinecke <hare@kernel.org>, linux-nvme@lists.infradead.org, 
 stable@vger.kernel.org, Sihyeon Park <me@7xz.dev>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797657219; l=5659;
 i=me@7xz.dev; s=20261218; h=from:subject:message-id;
 bh=c2pnrs9qTCtUITnelHD8OWMBpLtrL+6ZyYsek6rOxAU=;
 b=Li1edQW5Oah39EeytMUB5dqYLLqTrjoNbE3wfxC9GcTJitrxXLI5WgTLtsMDHXbAcMA+xGZcA
 setXUxkuz+sDxyLY6s+rbyLylYAQ3L8NqpqnumtrwDP7fq7JHM/xcx1
X-Developer-Key: i=me@7xz.dev; a=ed25519;
 pk=lYky2gsIcPW+uVpKPuhniUu5fxwShp/FaNs+A+fIzIQ=
X-Endpoint-Received: by B4 Relay for me@7xz.dev/20261218 with auth_id=1924
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since commit c91a20129185 ("nvmet-auth: authenticate on admin queue
only") I/O queues do not run DH-HMAC-CHAP and rely on the admin queue
having authenticated. nvmet_execute_io_connect() however attaches an I/O
queue to an existing controller based only on the subsystem NQN, host NQN
and controller ID from the Connect data, none of which is secret. Nothing
ties the new queue to the connection that authenticated the admin queue,
so a peer that does not hold the host's DH-HMAC-CHAP secret can add an
I/O queue to an authenticated and enabled controller and access its
namespaces.

The same holds for controllers whose admin queue uses TLS, which
includes secure channel concatenation: nvmet_setup_auth() skips
DH-HMAC-CHAP on a TLS admin queue, and on a port that does not require
TLS (which secure channel concatenation needs) an I/O queue Connect over
plain TCP is accepted for such a controller.

Record the admin queue's TLS PSK in the controller and accept an I/O
queue Connect only over a connection using the same PSK, or using no TLS
when the admin queue did not use TLS. I/O queues without TLS have to
authenticate on their own again, as they did before that commit. I/O
queues that use the admin queue's PSK keep relying on the admin queue's
authentication, which secure channel concatenation needs because the
host does not authenticate its I/O queues there.

Tested in QEMU on v7.4-rc7 with a Linux host using DH-HMAC-CHAP and
with a Linux host using secure channel concatenation: the hosts connect
and do I/O as before, and an I/O queue Connect from a peer without the
secret, or over plain TCP to a TLS controller, can no longer be used for
I/O.

This was found and fixed with AI assistance.

Fixes: c91a20129185 ("nvmet-auth: authenticate on admin queue only")
Fixes: fa2e0f8bbc68 ("nvmet-tcp: support secure channel concatenation")
Cc: stable@vger.kernel.org
Signed-off-by: Sihyeon Park <me@7xz.dev>
---
Changes in v2:
- Set ctrl->admin_tls_keyid before the controller is added to
  subsys->ctrls, so an I/O queue Connect cannot see it unset
  (reported by Sashiko).
- Link to v1: https://lore.kernel.org/r/20261218-nvmet-io-connect-fix-v1-1-2aeb8316ec45@7xz.dev
---
 drivers/nvme/target/auth.c        |  6 +++++-
 drivers/nvme/target/core.c        |  2 ++
 drivers/nvme/target/fabrics-cmd.c | 16 ++++++++++++----
 drivers/nvme/target/nvmet.h       |  1 +
 4 files changed, 20 insertions(+), 5 deletions(-)

diff --git a/drivers/nvme/target/auth.c b/drivers/nvme/target/auth.c
index a4a2a5cfd8..e1dba6338a 100644
--- a/drivers/nvme/target/auth.c
+++ b/drivers/nvme/target/auth.c
@@ -281,7 +281,11 @@ void nvmet_destroy_auth(struct nvmet_ctrl *ctrl)
 bool nvmet_check_auth_status(struct nvmet_req *req)
 {
 	if (req->sq->ctrl->host_key) {
-		if (req->sq->qid > 0)
+		/*
+		 * An I/O queue that uses the admin queue's TLS PSK (checked at
+		 * Connect time) relies on the admin queue's authentication.
+		 */
+		if (req->sq->qid > 0 && nvmet_queue_tls_keyid(req->sq))
 			return true;
 		if (!req->sq->authenticated)
 			return false;
diff --git a/drivers/nvme/target/core.c b/drivers/nvme/target/core.c
index e31d65228c..94c3991ea8 100644
--- a/drivers/nvme/target/core.c
+++ b/drivers/nvme/target/core.c
@@ -1681,6 +1681,8 @@ struct nvmet_ctrl *nvmet_alloc_ctrl(struct nvmet_alloc_ctrl_args *args)
 	memcpy(ctrl->hostnqn, args->hostnqn, NVMF_NQN_SIZE);
 	if (args->hostid)
 		uuid_copy(&ctrl->hostid, args->hostid);
+	/* Set before the controller can be found by I/O queue Connect */
+	ctrl->admin_tls_keyid = nvmet_queue_tls_keyid(args->sq);
 
 	kref_init(&ctrl->ref);
 	ctrl->subsys = subsys;
diff --git a/drivers/nvme/target/fabrics-cmd.c b/drivers/nvme/target/fabrics-cmd.c
index 35d8c2abfc..43c13b36bc 100644
--- a/drivers/nvme/target/fabrics-cmd.c
+++ b/drivers/nvme/target/fabrics-cmd.c
@@ -253,10 +253,6 @@ static u32 nvmet_connect_result(struct nvmet_ctrl *ctrl, struct nvmet_sq *sq)
 	bool needs_auth = nvmet_has_auth(ctrl, sq);
 	key_serial_t keyid = nvmet_queue_tls_keyid(sq);
 
-	/* Do not authenticate I/O queues */
-	if (sq->qid)
-		needs_auth = false;
-
 	if (keyid)
 		pr_debug("%s: ctrl %d qid %d should %sauthenticate, tls psk %08x\n",
 			 __func__, ctrl->cntlid, sq->qid,
@@ -376,6 +372,18 @@ static void nvmet_execute_io_connect(struct nvmet_req *req)
 		goto out;
 	}
 
+	/*
+	 * The Connect data only names the subsystem, the host NQN and the
+	 * controller ID, none of which is secret. An I/O queue may only join
+	 * a controller over the same secure channel as its admin queue.
+	 */
+	if (nvmet_queue_tls_keyid(req->sq) != ctrl->admin_tls_keyid) {
+		pr_warn("ctrl %d qid %d: TLS PSK does not match the admin queue\n",
+			ctrl->cntlid, qid);
+		status = NVME_SC_CONNECT_INVALID_HOST | NVME_STATUS_DNR;
+		goto out_ctrl_put;
+	}
+
 	if (unlikely(qid > ctrl->max_qid)) {
 		pr_warn("invalid queue id (%d)\n", qid);
 		status = NVME_SC_CONNECT_INVALID_PARAM | NVME_STATUS_DNR;
diff --git a/drivers/nvme/target/nvmet.h b/drivers/nvme/target/nvmet.h
index e33884a81e..fd4f397c7a 100644
--- a/drivers/nvme/target/nvmet.h
+++ b/drivers/nvme/target/nvmet.h
@@ -308,6 +308,7 @@ struct nvmet_ctrl {
 	struct nvme_error_slot	slots[NVMET_ERROR_LOG_SLOTS];
 	bool			pi_support;
 	bool			concat;
+	key_serial_t		admin_tls_keyid;
 #ifdef CONFIG_NVME_TARGET_AUTH
 	struct nvme_dhchap_key	*host_key;
 	struct nvme_dhchap_key	*ctrl_key;

---
base-commit: 93204efc930bd7e1d6c4ac323e77b7d1bd856023
change-id: 20261218-nvmet-io-connect-fix-36b31db9b179

Best regards,
-- 
Sihyeon Park <me@7xz.dev>

