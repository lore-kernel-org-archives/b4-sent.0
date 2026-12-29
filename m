From: Christopher Griffin <christophergriffin05@gmail.com>
Date: Tue, 29 Dec 2026 12:04:06 -0600
Subject: [PATCH RFC 1/2] remoteproc: qcom: pas: Move the memory assignment
 functions up
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-pas-memory-each-start-v1-1-80d492c08c83@gmail.com>
References: <20261229-pas-memory-each-start-v1-0-80d492c08c83@gmail.com>
In-Reply-To: <20261229-pas-memory-each-start-v1-0-80d492c08c83@gmail.com>
To: Bjorn Andersson <andersson@kernel.org>, 
 Mathieu Poirier <mathieu.poirier@linaro.org>
Cc: linux-arm-msm@vger.kernel.org, linux-remoteproc@vger.kernel.org, 
 linux-kernel@vger.kernel.org, 
 Christopher Griffin <christophergriffin05@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798567445; l=5106;
 i=christophergriffin05@gmail.com; s=20261024; h=from:subject:message-id;
 bh=TPEIOHyhqHs37bHs+SDvP07Ev1vxgJsSkq0+YAZgrZ0=;
 b=4onC8KBJQ+BvD7amMz1DZQxFsNf5akaRNX7VL5srX9eL0KDgRGHVZmINIapCV1HlZjo3M/xsm
 ff9ScC70iHLAiOdGa+RS1yBA8+vycCfYIWDVflTQnAXO9VdwDWVX4qz
X-Developer-Key: i=christophergriffin05@gmail.com; a=ed25519;
 pk=oa9tkTNpiGoFWdGvpDHXLSobApmsh9BfrJRJrRJAvWA=
X-Endpoint-Received: by B4 Relay for christophergriffin05@gmail.com/20261024 with auth_id=1309
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The next patch calls qcom_pas_assign_memory_region() and
qcom_pas_unassign_memory_region() from qcom_pas_start() and
qcom_pas_stop(). Move both in front of these. No functional change.

Signed-off-by: Christopher Griffin <christophergriffin05@gmail.com>
---
 drivers/remoteproc/qcom_q6v5_pas.c | 146 ++++++++++++++++++-------------------
 1 file changed, 73 insertions(+), 73 deletions(-)

diff --git a/drivers/remoteproc/qcom_q6v5_pas.c b/drivers/remoteproc/qcom_q6v5_pas.c
index 57a111a0d..4196b93d4 100644
--- a/drivers/remoteproc/qcom_q6v5_pas.c
+++ b/drivers/remoteproc/qcom_q6v5_pas.c
@@ -305,6 +305,79 @@ static int qcom_pas_map_carveout(struct rproc *rproc, phys_addr_t mem_phys, size
 	return ret;
 }
 
+static int qcom_pas_assign_memory_region(struct qcom_pas *pas)
+{
+	struct qcom_scm_vmperm perm[MAX_ASSIGN_COUNT];
+	unsigned int perm_size;
+	int offset;
+	int ret;
+
+	if (!pas->region_assign_idx)
+		return 0;
+
+	for (offset = 0; offset < pas->region_assign_count; ++offset) {
+		struct resource res;
+
+		ret = of_reserved_mem_region_to_resource(pas->dev->of_node,
+							 pas->region_assign_idx + offset,
+							 &res);
+		if (ret) {
+			dev_err(pas->dev, "unable to resolve shareable memory-region index %d\n",
+				offset);
+			return ret;
+		}
+
+		if (pas->region_assign_shared)  {
+			perm[0].vmid = QCOM_SCM_VMID_HLOS;
+			perm[0].perm = QCOM_SCM_PERM_RW;
+			perm[1].vmid = pas->region_assign_vmid;
+			perm[1].perm = QCOM_SCM_PERM_RW;
+			perm_size = 2;
+		} else {
+			perm[0].vmid = pas->region_assign_vmid;
+			perm[0].perm = QCOM_SCM_PERM_RW;
+			perm_size = 1;
+		}
+
+		pas->region_assign_phys[offset] = res.start;
+		pas->region_assign_size[offset] = resource_size(&res);
+		pas->region_assign_owners[offset] = BIT(QCOM_SCM_VMID_HLOS);
+
+		ret = qcom_scm_assign_mem(pas->region_assign_phys[offset],
+					  pas->region_assign_size[offset],
+					  &pas->region_assign_owners[offset],
+					  perm, perm_size);
+		if (ret < 0) {
+			dev_err(pas->dev, "assign memory %d failed\n", offset);
+			return ret;
+		}
+	}
+
+	return 0;
+}
+
+static void qcom_pas_unassign_memory_region(struct qcom_pas *pas)
+{
+	struct qcom_scm_vmperm perm;
+	int offset;
+	int ret;
+
+	if (!pas->region_assign_idx || pas->region_assign_shared)
+		return;
+
+	for (offset = 0; offset < pas->region_assign_count; ++offset) {
+		perm.vmid = QCOM_SCM_VMID_HLOS;
+		perm.perm = QCOM_SCM_PERM_RW;
+
+		ret = qcom_scm_assign_mem(pas->region_assign_phys[offset],
+					  pas->region_assign_size[offset],
+					  &pas->region_assign_owners[offset],
+					  &perm, 1);
+		if (ret < 0)
+			dev_err(pas->dev, "unassign memory %d failed\n", offset);
+	}
+}
+
 static int qcom_pas_start(struct rproc *rproc)
 {
 	struct qcom_pas *pas = rproc->priv;
@@ -773,79 +846,6 @@ static int qcom_pas_alloc_memory_region(struct qcom_pas *pas)
 	return 0;
 }
 
-static int qcom_pas_assign_memory_region(struct qcom_pas *pas)
-{
-	struct qcom_scm_vmperm perm[MAX_ASSIGN_COUNT];
-	unsigned int perm_size;
-	int offset;
-	int ret;
-
-	if (!pas->region_assign_idx)
-		return 0;
-
-	for (offset = 0; offset < pas->region_assign_count; ++offset) {
-		struct resource res;
-
-		ret = of_reserved_mem_region_to_resource(pas->dev->of_node,
-							 pas->region_assign_idx + offset,
-							 &res);
-		if (ret) {
-			dev_err(pas->dev, "unable to resolve shareable memory-region index %d\n",
-				offset);
-			return ret;
-		}
-
-		if (pas->region_assign_shared)  {
-			perm[0].vmid = QCOM_SCM_VMID_HLOS;
-			perm[0].perm = QCOM_SCM_PERM_RW;
-			perm[1].vmid = pas->region_assign_vmid;
-			perm[1].perm = QCOM_SCM_PERM_RW;
-			perm_size = 2;
-		} else {
-			perm[0].vmid = pas->region_assign_vmid;
-			perm[0].perm = QCOM_SCM_PERM_RW;
-			perm_size = 1;
-		}
-
-		pas->region_assign_phys[offset] = res.start;
-		pas->region_assign_size[offset] = resource_size(&res);
-		pas->region_assign_owners[offset] = BIT(QCOM_SCM_VMID_HLOS);
-
-		ret = qcom_scm_assign_mem(pas->region_assign_phys[offset],
-					  pas->region_assign_size[offset],
-					  &pas->region_assign_owners[offset],
-					  perm, perm_size);
-		if (ret < 0) {
-			dev_err(pas->dev, "assign memory %d failed\n", offset);
-			return ret;
-		}
-	}
-
-	return 0;
-}
-
-static void qcom_pas_unassign_memory_region(struct qcom_pas *pas)
-{
-	struct qcom_scm_vmperm perm;
-	int offset;
-	int ret;
-
-	if (!pas->region_assign_idx || pas->region_assign_shared)
-		return;
-
-	for (offset = 0; offset < pas->region_assign_count; ++offset) {
-		perm.vmid = QCOM_SCM_VMID_HLOS;
-		perm.perm = QCOM_SCM_PERM_RW;
-
-		ret = qcom_scm_assign_mem(pas->region_assign_phys[offset],
-					  pas->region_assign_size[offset],
-					  &pas->region_assign_owners[offset],
-					  &perm, 1);
-		if (ret < 0)
-			dev_err(pas->dev, "unassign memory %d failed\n", offset);
-	}
-}
-
 static int qcom_pas_setup_tmd(struct qcom_pas *pas, const struct qcom_pas_data *desc)
 {
 	struct qmi_tmd_client *tmd_inst;

-- 
2.43.0

