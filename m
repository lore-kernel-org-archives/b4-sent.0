From: Christopher Griffin <christophergriffin05@gmail.com>
Date: Tue, 29 Dec 2026 12:04:07 -0600
Subject: [PATCH RFC 2/2] remoteproc: qcom: pas: Hand the extra memory over
 at each start
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-pas-memory-each-start-v1-2-80d492c08c83@gmail.com>
References: <20261229-pas-memory-each-start-v1-0-80d492c08c83@gmail.com>
In-Reply-To: <20261229-pas-memory-each-start-v1-0-80d492c08c83@gmail.com>
To: Bjorn Andersson <andersson@kernel.org>, 
 Mathieu Poirier <mathieu.poirier@linaro.org>
Cc: linux-arm-msm@vger.kernel.org, linux-remoteproc@vger.kernel.org, 
 linux-kernel@vger.kernel.org, 
 Christopher Griffin <christophergriffin05@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798567445; l=4544;
 i=christophergriffin05@gmail.com; s=20261024; h=from:subject:message-id;
 bh=y8rDH0eCLoA/ohrs6oHNWlOeU2jdh/XYdteC0WthdKw=;
 b=O8jHYxi0LS7sXZWDtwdKq7MJtAODPlO3iw++j9obrV6f4fCG0va3nXVi+Ec7xj5PJapUQgpL7
 XuMkTzrPJBTCifhG5mSMUaBnftDtYtynEUfkXVcOakVvCUNmu0+v0Jo
X-Developer-Key: i=christophergriffin05@gmail.com; a=ed25519;
 pk=oa9tkTNpiGoFWdGvpDHXLSobApmsh9BfrJRJrRJAvWA=
X-Endpoint-Received: by B4 Relay for christophergriffin05@gmail.com/20261024 with auth_id=1309
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Some modems need extra memory regions that are assigned to their VMID.
They are assigned once, when the driver probes, and come back to Linux
only when it is removed. A stop and a start in between leave them with
the modem.

On an SDX72 (the SDX75 family, three regions) the second start of the
modem in one boot reset the whole system. The secure world had accepted
and released the modem, and the reset came while the driver waited for
its ready interrupt. The vendor driver takes the regions back after each
shutdown and assigns them again first thing at each start, and restarts
the modem on the same device.

Do the same: take regions that are not shared with Linux back at a stop,
if both the modem and its device tree image are shut down, and assign
them in qcom_pas_start(). The assignment in probe stays, so the first
start is as before. If a region does not come back, let the stop fail:
the modem must then not be started again.

Recovery from a crash uses the same stop and start.

Shared regions, as those of the CDSP, stay assigned all the time.

Signed-off-by: Christopher Griffin <christophergriffin05@gmail.com>
---
 drivers/remoteproc/qcom_q6v5_pas.c | 42 +++++++++++++++++++++++++++++++++++---
 1 file changed, 39 insertions(+), 3 deletions(-)

diff --git a/drivers/remoteproc/qcom_q6v5_pas.c b/drivers/remoteproc/qcom_q6v5_pas.c
index 4196b93d4..628e70b73 100644
--- a/drivers/remoteproc/qcom_q6v5_pas.c
+++ b/drivers/remoteproc/qcom_q6v5_pas.c
@@ -318,6 +318,11 @@ static int qcom_pas_assign_memory_region(struct qcom_pas *pas)
 	for (offset = 0; offset < pas->region_assign_count; ++offset) {
 		struct resource res;
 
+		/* Nothing to do for a region that was handed over before */
+		if (pas->region_assign_owners[offset] &&
+		    !(pas->region_assign_owners[offset] & BIT(QCOM_SCM_VMID_HLOS)))
+			continue;
+
 		ret = of_reserved_mem_region_to_resource(pas->dev->of_node,
 							 pas->region_assign_idx + offset,
 							 &res);
@@ -356,16 +361,22 @@ static int qcom_pas_assign_memory_region(struct qcom_pas *pas)
 	return 0;
 }
 
-static void qcom_pas_unassign_memory_region(struct qcom_pas *pas)
+static int qcom_pas_unassign_memory_region(struct qcom_pas *pas)
 {
 	struct qcom_scm_vmperm perm;
+	int err = 0;
 	int offset;
 	int ret;
 
 	if (!pas->region_assign_idx || pas->region_assign_shared)
-		return;
+		return 0;
 
 	for (offset = 0; offset < pas->region_assign_count; ++offset) {
+		/* Skip a region that was never handed over, or is back already */
+		if (!pas->region_assign_owners[offset] ||
+		    pas->region_assign_owners[offset] & BIT(QCOM_SCM_VMID_HLOS))
+			continue;
+
 		perm.vmid = QCOM_SCM_VMID_HLOS;
 		perm.perm = QCOM_SCM_PERM_RW;
 
@@ -373,9 +384,13 @@ static void qcom_pas_unassign_memory_region(struct qcom_pas *pas)
 					  pas->region_assign_size[offset],
 					  &pas->region_assign_owners[offset],
 					  &perm, 1);
-		if (ret < 0)
+		if (ret < 0) {
 			dev_err(pas->dev, "unassign memory %d failed\n", offset);
+			err = ret;
+		}
 	}
+
+	return err;
 }
 
 static int qcom_pas_start(struct rproc *rproc)
@@ -387,6 +402,13 @@ static int qcom_pas_start(struct rproc *rproc)
 	if (ret)
 		return ret;
 
+	/* Shared regions stay assigned from probe to remove */
+	if (!pas->region_assign_shared) {
+		ret = qcom_pas_assign_memory_region(pas);
+		if (ret)
+			goto disable_irqs;
+	}
+
 	ret = qcom_pas_pds_enable(pas, pas->proxy_pds, pas->proxy_pd_count);
 	if (ret < 0)
 		goto disable_irqs;
@@ -505,8 +527,10 @@ static void qcom_pas_handover(struct qcom_q6v5 *q6v5)
 static int qcom_pas_stop(struct rproc *rproc)
 {
 	struct qcom_pas *pas = rproc->priv;
+	bool stopped;
 	int handover;
 	int dtb_ret;
+	int err;
 	int ret;
 
 	ret = qcom_q6v5_request_stop(&pas->q6v5, pas->sysmon);
@@ -533,6 +557,8 @@ static int qcom_pas_stop(struct rproc *rproc)
 
 	qcom_pas_unmap_carveout(rproc, pas->mem_phys, pas->mem_size);
 
+	stopped = !ret;
+
 	handover = qcom_q6v5_unprepare(&pas->q6v5);
 	if (handover)
 		qcom_pas_handover(&pas->q6v5);
@@ -540,6 +566,16 @@ static int qcom_pas_stop(struct rproc *rproc)
 	if (pas->smem_host_id)
 		ret = qcom_smem_bust_hwspin_lock_by_host(pas->smem_host_id);
 
+	/*
+	 * Take the memory back only from a remote processor that is off. It is
+	 * handed over again at the next start.
+	 */
+	if (stopped) {
+		err = qcom_pas_unassign_memory_region(pas);
+		if (err)
+			ret = err;
+	}
+
 	return ret;
 }
 

-- 
2.43.0

