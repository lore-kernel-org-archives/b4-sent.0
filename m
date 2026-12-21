From: Sihyeon Park <me@7xz.dev>
Date: Mon, 21 Dec 2026 19:34:21 +0900
Subject: [PATCH] nvmet: check the TLS PSK identity against the Connect data
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-nvmet-psk-identity-fix-v1-1-917fc58ced1d@7xz.dev>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x2M0QqDMAxFf0XybKAJKnO/MnyQGmcYdtKWMpH++
 4KP5x7uuSBJVEnwbC6IUjTpNxhQ24Df5vAW1MUY2PFAzISh7JLxSB8TErLmE1f94ej54bueaSU
 Hdj6i2HyHX1Otfz6dAspoAAAA
X-Change-ID: 20261221-nvmet-psk-identity-fix-9c28c4521f10
To: Hannes Reinecke <hare@suse.de>, Christoph Hellwig <hch@lst.de>, 
 Sagi Grimberg <sagi@grimberg.me>, Chaitanya Kulkarni <kch@nvidia.com>, 
 Keith Busch <kbusch@kernel.org>
Cc: Hannes Reinecke <hare@kernel.org>, linux-nvme@lists.infradead.org, 
 Mykola Marzhan <mykola@meshstor.io>, stable@vger.kernel.org, 
 Sihyeon Park <me@7xz.dev>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797849261; l=6193;
 i=me@7xz.dev; s=20261218; h=from:subject:message-id;
 bh=TksTDLAcr8SfC+fM4/A7b6FrV/DdzDINVDqyJjkdWO0=;
 b=WEgRPfUJOQUZIt0Heg8pFsoaDOmnH/4OpI7irpak7wlUo4Rkl3r/wSV/j8W5LWqsueAj4leDJ
 eQ/y0uA8l1eBtAwGcYTqFkba1iUZdDtyithpvWPOyYOX625ZJcpmEiw
X-Developer-Key: i=me@7xz.dev; a=ed25519;
 pk=lYky2gsIcPW+uVpKPuhniUu5fxwShp/FaNs+A+fIzIQ=
X-Endpoint-Received: by B4 Relay for me@7xz.dev/20261218 with auth_id=1924
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The identity of a TLS PSK names the host NQN and the subsystem NQN the
PSK was configured or generated for. nvmet-tcp keeps the key that was
used for the handshake, but nothing checks that it belongs to the host
and the subsystem named in the Connect data. A host holding the PSK of
one allowed host can therefore connect to a subsystem as another
allowed host. Since commit fa2e0f8bbc68 ("nvmet-tcp: support secure
channel concatenation") DH-HMAC-CHAP is skipped on TLS connections, so
a DH-HMAC-CHAP key configured for that other host does not prevent it
either.

Check the PSK identity when allocating a controller and on I/O queue
Connect, and fail the Connect with Invalid Host when it does not name
the host NQN and the subsystem NQN of the Connect data. For the
discovery subsystem only the host NQN is checked, as a host may reach it
with a PSK for another subsystem.

Tested in QEMU on v7.4-rc7 with Linux hosts using configured PSKs on a
port that requires TLS, and with a Linux host using secure channel
concatenation: the hosts connect, do I/O and reach the discovery
controller as before, and a Connect naming a host other than the one in
the PSK identity is rejected, for an I/O subsystem and for discovery.

This was found and fixed with AI assistance.

Fixes: 675b453e0241 ("nvmet-tcp: enable TLS handshake upcall")
Cc: stable@vger.kernel.org
Signed-off-by: Sihyeon Park <me@7xz.dev>
---
This applies on top of "nvmet: tie I/O queues to the admin queue's
authentication" v3:
https://lore.kernel.org/linux-nvme/20261221-nvmet-io-connect-fix-v3-1-eab7be900f15@7xz.dev/
Both change nvmet_execute_io_connect(). A version for mainline alone
is ready if preferred.
---
 drivers/nvme/target/core.c        | 52 +++++++++++++++++++++++++++++++++++++++
 drivers/nvme/target/fabrics-cmd.c |  8 ++++++
 drivers/nvme/target/nvmet.h       |  9 +++++++
 3 files changed, 69 insertions(+)

diff --git a/drivers/nvme/target/core.c b/drivers/nvme/target/core.c
index 52f9048036..3e58181b19 100644
--- a/drivers/nvme/target/core.c
+++ b/drivers/nvme/target/core.c
@@ -1613,10 +1613,47 @@ static void nvmet_fatal_error_handler(struct work_struct *work)
 	ctrl->ops->delete_ctrl(ctrl);
 }
 
+#ifdef CONFIG_NVME_TARGET_TCP_TLS
+/*
+ * The PSK identity of a TLS connection is the description of its key:
+ * "NVMe<version><R|G><hash> <hostnqn> <subsysnqn>", optionally followed by
+ * " <digest>". It names the host and the subsystem the PSK was configured
+ * or generated for. Check that it names the host and the subsystem given in
+ * the Connect data; a NULL subsysnqn only checks the host.
+ */
+bool nvmet_tls_identity_match(struct nvmet_sq *sq, const char *hostnqn,
+			      const char *subsysnqn)
+{
+	const char *id;
+	size_t len;
+
+	if (!sq || !sq->tls_key)
+		return true;
+
+	id = sq->tls_key->description;
+	if (!id || strncmp(id, "NVMe", 4) || strnlen(id, 9) < 9 || id[8] != ' ')
+		return false;
+	id += 9;
+
+	len = strlen(hostnqn);
+	if (strncmp(id, hostnqn, len) || id[len] != ' ')
+		return false;
+	if (!subsysnqn)
+		return true;
+	id += len + 1;
+
+	len = strlen(subsysnqn);
+	if (strncmp(id, subsysnqn, len))
+		return false;
+	return id[len] == '\0' || id[len] == ' ';
+}
+#endif
+
 struct nvmet_ctrl *nvmet_alloc_ctrl(struct nvmet_alloc_ctrl_args *args)
 {
 	struct nvmet_subsys *subsys;
 	struct nvmet_ctrl *ctrl;
+	const char *tls_subsysnqn;
 	u32 kato = args->kato;
 	u8 dhchap_status;
 	int ret;
@@ -1649,6 +1686,21 @@ struct nvmet_ctrl *nvmet_alloc_ctrl(struct nvmet_alloc_ctrl_args *args)
 	}
 	up_read(&nvmet_config_sem);
 
+	/*
+	 * A TLS PSK only authenticates the host it was configured or generated
+	 * for. The discovery subsystem may be reached with a PSK for another
+	 * subsystem, so only the host is checked there.
+	 */
+	tls_subsysnqn = nvmet_is_disc_subsys(subsys) ? NULL : args->subsysnqn;
+	if (!nvmet_tls_identity_match(args->sq, args->hostnqn, tls_subsysnqn)) {
+		pr_warn("connect by host %s for subsystem %s: TLS PSK identity does not match\n",
+			args->hostnqn, args->subsysnqn);
+		args->result = IPO_IATTR_CONNECT_DATA(hostnqn);
+		args->status = NVME_SC_CONNECT_INVALID_HOST | NVME_STATUS_DNR;
+		args->error_loc = offsetof(struct nvme_common_command, dptr);
+		goto out_put_subsystem;
+	}
+
 	args->status = NVME_SC_INTERNAL;
 	ctrl = kzalloc_obj(*ctrl);
 	if (!ctrl)
diff --git a/drivers/nvme/target/fabrics-cmd.c b/drivers/nvme/target/fabrics-cmd.c
index 43c13b36bc..4661c7ffa5 100644
--- a/drivers/nvme/target/fabrics-cmd.c
+++ b/drivers/nvme/target/fabrics-cmd.c
@@ -372,6 +372,14 @@ static void nvmet_execute_io_connect(struct nvmet_req *req)
 		goto out;
 	}
 
+	if (!nvmet_tls_identity_match(req->sq, d->hostnqn, d->subsysnqn)) {
+		pr_warn("ctrl %d qid %d: TLS PSK identity does not match\n",
+			ctrl->cntlid, qid);
+		req->cqe->result.u32 = IPO_IATTR_CONNECT_DATA(hostnqn);
+		status = NVME_SC_CONNECT_INVALID_HOST | NVME_STATUS_DNR;
+		goto out_ctrl_put;
+	}
+
 	/*
 	 * The Connect data only names the subsystem, the host NQN and the
 	 * controller ID, none of which is secret. An I/O queue may only join
diff --git a/drivers/nvme/target/nvmet.h b/drivers/nvme/target/nvmet.h
index fd4f397c7a..c232ab8e85 100644
--- a/drivers/nvme/target/nvmet.h
+++ b/drivers/nvme/target/nvmet.h
@@ -990,9 +990,18 @@ static inline void nvmet_sq_put_tls_key(struct nvmet_sq *sq)
 		sq->tls_key = NULL;
 	}
 }
+
+bool nvmet_tls_identity_match(struct nvmet_sq *sq, const char *hostnqn,
+			      const char *subsysnqn);
 #else
 static inline key_serial_t nvmet_queue_tls_keyid(struct nvmet_sq *sq) { return 0; }
 static inline void nvmet_sq_put_tls_key(struct nvmet_sq *sq) {}
+static inline bool nvmet_tls_identity_match(struct nvmet_sq *sq,
+					    const char *hostnqn,
+					    const char *subsysnqn)
+{
+	return true;
+}
 #endif
 #ifdef CONFIG_NVME_TARGET_AUTH
 u32 nvmet_auth_send_data_len(struct nvmet_req *req);

---
base-commit: f5514ca8b7236bd7c2ad701205a4cadccfd085ec
change-id: 20261221-nvmet-psk-identity-fix-9c28c4521f10

Best regards,
-- 
Sihyeon Park <me@7xz.dev>

