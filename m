From: Dickson Wu <dickson.wu@certik.com>
Date: Sun, 13 Dec 2026 23:44:24 +0000
Subject: [PATCH 6.1.y] net/mlx5e: Avoid WARN_ON when configuring MQPRIO
 with HTB offload enabled
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-mlx5mqprio-61-v1-1-935496393079@certik.com>
X-B4-Tracking: v=1; b=H4sIANctH2sC/1WNzQ7CIBCEX6XZs1uFBmJ8FeOBn9ViWqhsNTVN3
 13Qk8f5MvPNCkw5EMOpWSHTK3BIsQSxa8D1Jt4Igy8Z5EFqIUWH47Co8THlkFALVE51Xkl7VKS
 hbKZM17B8fWfQrWjfcPlhfto7ubm6atEaJrTZRNdXxBT9nNKAle//PmDbPhi6JL+mAAAA
X-Change-ID: 20261213-mlx5mqprio-61-5c53d52b85e6
To: stable@vger.kernel.org
Cc: cjubran@nvidia.com, tariqt@nvidia.com, pabeni@redhat.com, 
 netdev@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797205463; l=3682;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=RNQ/sTUcEWPDc/1VMWDQCdPLG6IdG2DA+iRVjLXXgnA=;
 b=qqGCjjQNorjZPu9CtgZPlqB0WzwEU8r/u2ctobdK2KANyS9jGm9JnCbbpZRagfKo7quaBeWDB
 4meaBdGwFG1D8EZbjWBLpNVtbGoZCev0bJaeuI01EwQOsF5stO9fhey
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Carolina Jubran <cjubran@nvidia.com>

commit 689805dcc474c2accb5cffbbcea1c06ee4a54570 upstream.

When attempting to enable MQPRIO while HTB offload is already
configured, the driver currently returns `-EINVAL` and triggers a
`WARN_ON`, leading to an unnecessary call trace.

Update the code to handle this case more gracefully by returning
`-EOPNOTSUPP` instead, while also providing a helpful user message.

Signed-off-by: Carolina Jubran <cjubran@nvidia.com>
Reviewed-by: Yael Chemla <ychemla@nvidia.com>
Reviewed-by: Cosmin Ratiu <cratiu@nvidia.com>
Signed-off-by: Tariq Toukan <tariqt@nvidia.com>
Reviewed-by: Kalesh AP <kalesh-anakkur.purayil@broadcom.com>
Signed-off-by: Paolo Abeni <pabeni@redhat.com>
[ adapted to 6.1.y: pass extack from mqprio_init through the offload ]
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
6.1.y has no extack in struct tc_mqprio_qopt_offload, so this carries
the mqprio half of c54876cd5961 ("net/sched: pass netlink extack to
mqprio and taprio offload"): the new field and its init in
mqprio_init(). The mlx5 hunk is the upstream diff. 6.6.y took the fix
as 090c0ba179ea.

Tested on v6.1.194: allmodconfig W=1 builds of en_main.o and
sch_mqprio.o, base vs patched, no new warnings. x86 QEMU/KVM guests on
both kernels passed 17 software mqprio and htb qdisc cases. There was
no mlx5 hardware, so the HTB conflict path itself was not exercised.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.
---
 drivers/net/ethernet/mellanox/mlx5/core/en_main.c | 7 +++++--
 include/net/pkt_cls.h                             | 1 +
 net/sched/sch_mqprio.c                            | 5 ++++-
 3 files changed, 10 insertions(+), 3 deletions(-)

diff --git a/drivers/net/ethernet/mellanox/mlx5/core/en_main.c b/drivers/net/ethernet/mellanox/mlx5/core/en_main.c
index fb126c7e40c56..9bedad2cf4900 100644
--- a/drivers/net/ethernet/mellanox/mlx5/core/en_main.c
+++ b/drivers/net/ethernet/mellanox/mlx5/core/en_main.c
@@ -3539,8 +3539,11 @@ static int mlx5e_setup_tc_mqprio(struct mlx5e_priv *priv,
 	/* MQPRIO is another toplevel qdisc that can't be attached
 	 * simultaneously with the offloaded HTB.
 	 */
-	if (WARN_ON(mlx5e_selq_is_htb_enabled(&priv->selq)))
-		return -EINVAL;
+	if (mlx5e_selq_is_htb_enabled(&priv->selq)) {
+		NL_SET_ERR_MSG_MOD(mqprio->extack,
+				   "MQPRIO cannot be configured when HTB offload is enabled.");
+		return -EOPNOTSUPP;
+	}
 
 	switch (mqprio->mode) {
 	case TC_MQPRIO_MODE_DCB:
diff --git a/include/net/pkt_cls.h b/include/net/pkt_cls.h
index 7ab833b41d05f..cda1cb775e2a5 100644
--- a/include/net/pkt_cls.h
+++ b/include/net/pkt_cls.h
@@ -834,6 +834,7 @@ struct tc_cls_bpf_offload {
 struct tc_mqprio_qopt_offload {
 	/* struct tc_mqprio_qopt must always be the first element */
 	struct tc_mqprio_qopt qopt;
+	struct netlink_ext_ack *extack;
 	u16 mode;
 	u16 shaper;
 	u32 flags;
diff --git a/net/sched/sch_mqprio.c b/net/sched/sch_mqprio.c
index b99e0fe0229cf..97be58109027b 100644
--- a/net/sched/sch_mqprio.c
+++ b/net/sched/sch_mqprio.c
@@ -283,7 +283,10 @@ static int mqprio_init(struct Qdisc *sch, struct nlattr *opt,
 	 * supplied and verified mapping
 	 */
 	if (qopt->hw) {
-		struct tc_mqprio_qopt_offload mqprio = {.qopt = *qopt};
+		struct tc_mqprio_qopt_offload mqprio = {
+			.qopt = *qopt,
+			.extack = extack,
+		};
 
 		switch (priv->mode) {
 		case TC_MQPRIO_MODE_DCB:

---
base-commit: 4560fa720c48d7341a248bbd0d722db71ba6b421
change-id: 20261213-mlx5mqprio-61-5c53d52b85e6

Best regards,
--  
Dickson Wu <dickson.wu@certik.com>

