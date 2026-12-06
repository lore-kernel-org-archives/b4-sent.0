From: Robert Ijtsma <robertijtsma@gmail.com>
Date: Sun, 06 Dec 2026 20:31:44 +0100
Subject: [PATCH net-next 3/3] net: ipa: clean up IPA v4.1 register
 definition formatting
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-qcom-ipa-sc8180x-qsb-v1-3-07c845ffa369@gmail.com>
References: <20261206-qcom-ipa-sc8180x-qsb-v1-0-07c845ffa369@gmail.com>
In-Reply-To: <20261206-qcom-ipa-sc8180x-qsb-v1-0-07c845ffa369@gmail.com>
To: Alex Elder <elder@kernel.org>, Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>, 
 Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, 
 linux-arm-msm@vger.kernel.org, netdev@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Robert Ijtsma <robertijtsma@gmail.com>, 
 Alex Elder <elder@kernel.org>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796585503; l=6281;
 i=robertijtsma@gmail.com; s=20261122; h=from:subject:message-id;
 bh=gnYBhO8OvRbVK3+Qq0/1wNx27yp0NxLm7hZ5tVwZpEM=;
 b=pTzuh47SEwdW8dSgt9Ewe9UYVapFXoHDXTuFxxl9ayJ/EmOFe5Z9F1RBjE5NvtaXh/DDWfIev
 bSXba1qoHKkDkiP/eR8cbSA+86adlrCL3XDjpUbZuscNcE6bEhx38/J
X-Developer-Key: i=robertijtsma@gmail.com; a=ed25519;
 pk=qiDyKVqFicxFIR5sB5m+p9SWPKL2/+mMoiQnUx0C9P0=
X-Endpoint-Received: by B4 Relay for robertijtsma@gmail.com/20261122 with auth_id=1604
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Align ipa_reg-v4.1.c with the formatting conventions used in the other
IPA register definition files:
- Update the file copyright header.
- Align TIMER_BASE_VALUE and ENDP_RSRC_GRP field definitions and add
  their tick-count and reserved-bits comments.
- Place ENDP_INIT_CTRL (0x00000800) and ENDP_FILTER_ROUTER_HSH_CFG
  (0x0000085c) in register-offset order and remove the stray blank line
  in reg_array[].

Suggested-by: Alex Elder <elder@riscstar.com>
Signed-off-by: Robert Ijtsma <robertijtsma@gmail.com>
---
 drivers/net/ipa/reg/ipa_reg-v4.1.c | 77 ++++++++++++++++++++------------------
 1 file changed, 41 insertions(+), 36 deletions(-)

diff --git a/drivers/net/ipa/reg/ipa_reg-v4.1.c b/drivers/net/ipa/reg/ipa_reg-v4.1.c
index 5a80c4a5dc68..f112646d9ba2 100644
--- a/drivers/net/ipa/reg/ipa_reg-v4.1.c
+++ b/drivers/net/ipa/reg/ipa_reg-v4.1.c
@@ -1,6 +1,8 @@
 // SPDX-License-Identifier: GPL-2.0
 
-/* Copyright (C) 2022 Linaro Ltd. */
+/* Copyright (C) 2022-2024 Linaro Ltd.
+ * Copyright (C) 2026 Robert Ijtsma
+ */
 
 #include <linux/array_size.h>
 #include <linux/bits.h>
@@ -234,6 +236,14 @@ static const u32 reg_dst_rsrc_grp_23_rsrc_type_fmask[] = {
 REG_STRIDE_FIELDS(DST_RSRC_GRP_23_RSRC_TYPE, dst_rsrc_grp_23_rsrc_type,
 		  0x00000504, 0x0020);
 
+static const u32 reg_endp_init_ctrl_fmask[] = {
+						/* Bit 0 reserved */
+	[ENDP_DELAY]					= BIT(1),
+						/* Bits 2-31 reserved */
+};
+
+REG_STRIDE_FIELDS(ENDP_INIT_CTRL, endp_init_ctrl, 0x00000800, 0x0070);
+
 static const u32 reg_endp_init_cfg_fmask[] = {
 	[FRAG_OFFLOAD_EN]				= BIT(0),
 	[CS_OFFLOAD_EN]					= GENMASK(2, 1),
@@ -319,8 +329,9 @@ static const u32 reg_endp_init_hol_block_en_fmask[] = {
 REG_STRIDE_FIELDS(ENDP_INIT_HOL_BLOCK_EN, endp_init_hol_block_en,
 		  0x0000082c, 0x0070);
 
+/* Entire register is a tick count */
 static const u32 reg_endp_init_hol_block_timer_fmask[] = {
-	[TIMER_BASE_VALUE] = GENMASK(31, 0),
+	[TIMER_BASE_VALUE]				= GENMASK(31, 0),
 };
 
 REG_STRIDE_FIELDS(ENDP_INIT_HOL_BLOCK_TIMER, endp_init_hol_block_timer,
@@ -339,7 +350,8 @@ static const u32 reg_endp_init_deaggr_fmask[] = {
 REG_STRIDE_FIELDS(ENDP_INIT_DEAGGR, endp_init_deaggr, 0x00000834, 0x0070);
 
 static const u32 reg_endp_init_rsrc_grp_fmask[] = {
-	[ENDP_RSRC_GRP] = GENMASK(1, 0),
+	[ENDP_RSRC_GRP]					= GENMASK(1, 0),
+						/* Bits 2-31 reserved */
 };
 
 REG_STRIDE_FIELDS(ENDP_INIT_RSRC_GRP, endp_init_rsrc_grp, 0x00000838, 0x0070);
@@ -363,6 +375,30 @@ static const u32 reg_endp_status_fmask[] = {
 
 REG_STRIDE_FIELDS(ENDP_STATUS, endp_status, 0x00000840, 0x0070);
 
+static const u32 reg_endp_filter_router_hsh_cfg_fmask[] = {
+	[FILTER_HASH_MSK_SRC_ID]			= BIT(0),
+	[FILTER_HASH_MSK_SRC_IP]			= BIT(1),
+	[FILTER_HASH_MSK_DST_IP]			= BIT(2),
+	[FILTER_HASH_MSK_SRC_PORT]			= BIT(3),
+	[FILTER_HASH_MSK_DST_PORT]			= BIT(4),
+	[FILTER_HASH_MSK_PROTOCOL]			= BIT(5),
+	[FILTER_HASH_MSK_METADATA]			= BIT(6),
+	[FILTER_HASH_MSK_ALL]				= GENMASK(6, 0),
+						/* Bits 7-15 reserved */
+	[ROUTER_HASH_MSK_SRC_ID]			= BIT(16),
+	[ROUTER_HASH_MSK_SRC_IP]			= BIT(17),
+	[ROUTER_HASH_MSK_DST_IP]			= BIT(18),
+	[ROUTER_HASH_MSK_SRC_PORT]			= BIT(19),
+	[ROUTER_HASH_MSK_DST_PORT]			= BIT(20),
+	[ROUTER_HASH_MSK_PROTOCOL]			= BIT(21),
+	[ROUTER_HASH_MSK_METADATA]			= BIT(22),
+	[ROUTER_HASH_MSK_ALL]				= GENMASK(22, 16),
+						/* Bits 23-31 reserved */
+};
+
+REG_STRIDE_FIELDS(ENDP_FILTER_ROUTER_HSH_CFG, endp_filter_router_hsh_cfg,
+		  0x0000085c, 0x0070);
+
 /* Valid bits defined by enum ipa_irq_id; only used for GSI_EE_AP */
 REG(IPA_IRQ_STTS, ipa_irq_stts, 0x00003008 + 0x1000 * GSI_EE_AP);
 
@@ -391,46 +427,13 @@ REG_STRIDE(IRQ_SUSPEND_EN, irq_suspend_en,
 REG_STRIDE(IRQ_SUSPEND_CLR, irq_suspend_clr,
 	   0x00003038 + 0x1000 * GSI_EE_AP, 0x0004);
 
-static const u32 reg_endp_init_ctrl_fmask[] = {
-	[ENDP_DELAY]					= BIT(1),
-};
-
-REG_STRIDE_FIELDS(ENDP_INIT_CTRL, endp_init_ctrl, 0x800, 0x70);
-
-static const u32 reg_endp_filter_router_hsh_cfg_fmask[] = {
-	[FILTER_HASH_MSK_SRC_ID]			= BIT(0),
-	[FILTER_HASH_MSK_SRC_IP]			= BIT(1),
-	[FILTER_HASH_MSK_DST_IP]			= BIT(2),
-	[FILTER_HASH_MSK_SRC_PORT]			= BIT(3),
-	[FILTER_HASH_MSK_DST_PORT]			= BIT(4),
-	[FILTER_HASH_MSK_PROTOCOL]			= BIT(5),
-	[FILTER_HASH_MSK_METADATA]			= BIT(6),
-	[FILTER_HASH_MSK_ALL]				= GENMASK(6, 0),
-						/* Bits 7-15 reserved */
-	[ROUTER_HASH_MSK_SRC_ID]			= BIT(16),
-	[ROUTER_HASH_MSK_SRC_IP]			= BIT(17),
-	[ROUTER_HASH_MSK_DST_IP]			= BIT(18),
-	[ROUTER_HASH_MSK_SRC_PORT]			= BIT(19),
-	[ROUTER_HASH_MSK_DST_PORT]			= BIT(20),
-	[ROUTER_HASH_MSK_PROTOCOL]			= BIT(21),
-	[ROUTER_HASH_MSK_METADATA]			= BIT(22),
-	[ROUTER_HASH_MSK_ALL]				= GENMASK(22, 16),
-						/* Bits 23-31 reserved */
-};
-
-REG_STRIDE_FIELDS(ENDP_FILTER_ROUTER_HSH_CFG, endp_filter_router_hsh_cfg,
-		  0x0000085c, 0x0070);
-
 static const struct reg *reg_array[] = {
-	[ENDP_INIT_CTRL] = &reg_endp_init_ctrl,
-	[ENDP_FILTER_ROUTER_HSH_CFG] = &reg_endp_filter_router_hsh_cfg,
 	[COMP_CFG]			= &reg_comp_cfg,
 	[CLKON_CFG]			= &reg_clkon_cfg,
 	[ROUTE]				= &reg_route,
 	[SHARED_MEM_SIZE]		= &reg_shared_mem_size,
 	[QSB_MAX_WRITES]		= &reg_qsb_max_writes,
 	[QSB_MAX_READS]			= &reg_qsb_max_reads,
-
 	[FILT_ROUT_HASH_FLUSH]		= &reg_filt_rout_hash_flush,
 	[STATE_AGGR_ACTIVE]		= &reg_state_aggr_active,
 	[IPA_BCR]			= &reg_ipa_bcr,
@@ -444,6 +447,7 @@ static const struct reg *reg_array[] = {
 	[SRC_RSRC_GRP_23_RSRC_TYPE]	= &reg_src_rsrc_grp_23_rsrc_type,
 	[DST_RSRC_GRP_01_RSRC_TYPE]	= &reg_dst_rsrc_grp_01_rsrc_type,
 	[DST_RSRC_GRP_23_RSRC_TYPE]	= &reg_dst_rsrc_grp_23_rsrc_type,
+	[ENDP_INIT_CTRL]		= &reg_endp_init_ctrl,
 	[ENDP_INIT_CFG]			= &reg_endp_init_cfg,
 	[ENDP_INIT_NAT]			= &reg_endp_init_nat,
 	[ENDP_INIT_HDR]			= &reg_endp_init_hdr,
@@ -457,6 +461,7 @@ static const struct reg *reg_array[] = {
 	[ENDP_INIT_RSRC_GRP]		= &reg_endp_init_rsrc_grp,
 	[ENDP_INIT_SEQ]			= &reg_endp_init_seq,
 	[ENDP_STATUS]			= &reg_endp_status,
+	[ENDP_FILTER_ROUTER_HSH_CFG]	= &reg_endp_filter_router_hsh_cfg,
 	[IPA_IRQ_STTS]			= &reg_ipa_irq_stts,
 	[IPA_IRQ_EN]			= &reg_ipa_irq_en,
 	[IPA_IRQ_CLR]			= &reg_ipa_irq_clr,

-- 
2.56.1

