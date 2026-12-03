From: Manuel Janocha <manuel.janocha@amperfied.com>
Date: Thu, 03 Dec 2026 12:14:18 +0000
Subject: [PATCH net v4 4/4] net: ethernet: ti: cpsw_ale: verify ALE table
 reads
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-cpsw-ale-lock-v4-4-4ecfbc4bb042@amperfied.com>
References: <20261203-cpsw-ale-lock-v4-0-4ecfbc4bb042@amperfied.com>
In-Reply-To: <20261203-cpsw-ale-lock-v4-0-4ecfbc4bb042@amperfied.com>
To: Siddharth Vadapalli <s-vadapalli@ti.com>, 
 Roger Quadros <rogerq@kernel.org>, Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Vignesh Raghavendra <vigneshr@ti.com>
Cc: linux-omap@vger.kernel.org, netdev@vger.kernel.org, 
 Kuniyuki Iwashima <kuniyu@google.com>, 
 Manuel Janocha <manuel.janocha@amperfied.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796300057; l=15538;
 i=manuel.janocha@amperfied.com; s=20261127; h=from:subject:message-id;
 bh=PyX/AtUtrqeQV9q5zG8mnSiWzXK+LCsFIMh2HufFOes=;
 b=+lY7rV5cRBgYK1y2rC+OvmfohkyXaSLEAohxXOjeYPWBSv+e+tg67bM6s5evbojuOlE/saIga
 /OMFa+lKhFcD46TyawTZa4k4QQBzeSRdyShXH6BCjKc0aBhHK5WsoGw
X-Developer-Key: i=manuel.janocha@amperfied.com; a=ed25519;
 pk=DEqXiAa78UfHuuvMWJsylc0F41gl8N+i7WtqrDb4xCQ=
X-Endpoint-Received: by B4 Relay for manuel.janocha@amperfied.com/20261127 with auth_id=1666
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On the AM64 CPSW3G ALE (am64-cpswxg, as used on AM62x/AM625) a read of
an ALE table entry occasionally returns the contents of a different
table index, or all zeros, although the access sequence is the
documented one and is serialized by the ALE lock. Reading the data
words again does not help, the wrong value is latched; writing the
index to ALE_TBLCTL again and then reading returns the right entry.

The TRM states that after a write to ALE_TBLCTL any access to an ALE
register is stalled until the table operation completes, so software is
not expected to wait or poll. TI tracks the same symptom for the J7
CPSW ("j721e-cpswxg") as EXT_EP-12856, unresolved, with the workaround
to trigger the read twice. The evidence in this patch is only for the
am64-cpswxg ALE on AM625.

A wrong read is not harmless: when the entry at the index of the
untagged VLAN reads as free, cpsw_ale_match_free() hands that index out
and the next multicast address overwrites the VLAN entry. Untagged
receive on the port is then dead until the link goes down and up again.

In testing, either the first or the second of two consecutive reads was
the wrong one, so taking the second read is not sufficient. Add the
feature flag CPSW_ALE_F_TBL_READ_VERIFY and set it for am64-cpswxg.
am65-cpsw-nuss selects that ALE not only for AM64 and AM62x but also for
the J7200, J721E, J784S4 and J722S CPSWxG instances, so the flag applies
there as well. It was tested only on AM625; on the other SoCs it costs
the additional reads described below. The "j721e-cpswxg" ALE entry has
no user and is left unchanged. With the flag, read every entry twice,
each time after writing the index, and retry until both reads match.
Every table read then costs two index writes and six data reads instead
of one and three, and the loops over the table hold the ALE lock
correspondingly longer. Without the flag a read is one index write and
one read of the data words, as before.

After four unsuccessful tries warn (ratelimited) and return -EIO. The
callers leave the hardware entry alone in that case:

 - cpsw_ale_match_addr() and cpsw_ale_match_vlan() return -EIO at once.
   Skipping the entry would turn a match into "not found" and create a
   duplicate entry. The add functions return -EIO without allocating a
   free slot or writing, the delete functions return -EIO instead of
   -ENOENT.
 - The add, delete and modify functions that read a matched entry
   return -EIO if that read fails.
 - cpsw_ale_match_free() and cpsw_ale_find_ageable() skip the
   unreadable index.
 - cpsw_ale_flush_multicast(), cpsw_ale_set_unreg_mcast() and
   cpsw_ale_set_allmulti() skip the unreadable index and do not write
   it back.
 - cpsw_ale_dump() dumps all entries and returns -EIO if one of them
   could not be read. am65_cpsw_nuss_suspend() then fails the suspend
   before anything is stopped, so cpsw_ale_restore() never writes an
   unverified entry back on resume. The ethtool register dumps ignore
   the return value.

The check has a limit: two reads that latch the same wrong value are not
detected. In testing the two reads of a failing pair differed. The
give-up path was not seen on hardware.

Testing: AM625 board (PHYTEC phyCORE-AM62x, two CPSW ports in dual
EMAC mode with VLAN interfaces), reproducer as in the earlier
patch (multicast joins and leaves on both ports plus VLAN add and
delete, 120 seconds per run). On the TI vendor kernel 6.18, which has
the same table access code, the lock patch alone failed in 1 of 29 runs
and this patch alone, without the lock, failed in the first run with
torn entries. With both patches 400 runs passed, and the retry corrected
mismatching reads at index 0 and index 64. On net v7.4-rc3 with both
patches 60 runs passed.

Those runs used v2 of this patch (verification for all variants, no
error return). v3 was run with the whole series on net v7.4-rc3: 60 runs
passed (about 309000 multicast joins and 1196 VLAN add/delete cycles in
total), lockdep stayed silent and the give-up warning did not appear. v4
only adds the error return of cpsw_ale_dump() and its check in the
suspend path, which is compile-tested only.

Tooling: this patch and its changelog were prepared with an AI coding
assistant (Claude).

Fixes: 1dd3841033b3 ("net: ti: cpsw_ale: add driver data for AM64 CPSW3g")
Signed-off-by: Manuel Janocha <manuel.janocha@amperfied.com>
---
 drivers/net/ethernet/ti/am65-cpsw-nuss.c |   5 +-
 drivers/net/ethernet/ti/cpsw_ale.c       | 127 ++++++++++++++++++++++++-------
 drivers/net/ethernet/ti/cpsw_ale.h       |   2 +-
 3 files changed, 104 insertions(+), 30 deletions(-)

diff --git a/drivers/net/ethernet/ti/am65-cpsw-nuss.c b/drivers/net/ethernet/ti/am65-cpsw-nuss.c
index 0ad614582244..9c969f5af1b6 100644
--- a/drivers/net/ethernet/ti/am65-cpsw-nuss.c
+++ b/drivers/net/ethernet/ti/am65-cpsw-nuss.c
@@ -3723,7 +3723,10 @@ static int am65_cpsw_nuss_suspend(struct device *dev)
 	struct net_device *ndev;
 	int i, ret;
 
-	cpsw_ale_dump(common->ale, common->ale_context);
+	ret = cpsw_ale_dump(common->ale, common->ale_context);
+	if (ret)
+		return ret;
+
 	host_p->vid_context = readl(host_p->port_base + AM65_CPSW_PORT_VLAN_REG_OFFSET);
 	for (i = 0; i < common->port_num; i++) {
 		port = &common->ports[i];
diff --git a/drivers/net/ethernet/ti/cpsw_ale.c b/drivers/net/ethernet/ti/cpsw_ale.c
index 69861d451ce4..9d0d9fdb716c 100644
--- a/drivers/net/ethernet/ti/cpsw_ale.c
+++ b/drivers/net/ethernet/ti/cpsw_ale.c
@@ -81,6 +81,7 @@ struct ale_entry_fld {
 enum {
 	CPSW_ALE_F_STATUS_REG = BIT(0), /* Status register present */
 	CPSW_ALE_F_HW_AUTOAGING = BIT(1), /* HW auto aging */
+	CPSW_ALE_F_TBL_READ_VERIFY = BIT(2), /* Table reads must be verified */
 
 	CPSW_ALE_F_COUNT
 };
@@ -339,19 +340,50 @@ static inline void cpsw_ale_set_addr(u32 *ale_entry, const u8 *addr)
 		cpsw_ale_set_field(ale_entry, 40 - 8*i, 8, addr[i]);
 }
 
-static int cpsw_ale_read(struct cpsw_ale *ale, int idx, u32 *ale_entry)
+/*
+ * A table read occasionally returns the entry of another index or all
+ * zeros. Reading the data words again does not help, but writing the
+ * index again and reading returns the right entry. Either of two
+ * consecutive reads can be the wrong one, so read twice and compare.
+ */
+#define ALE_TABLE_READ_RETRIES	4
+
+static void cpsw_ale_read_entry(struct cpsw_ale *ale, int idx, u32 *ale_entry)
 {
 	int i;
 
-	WARN_ON(idx > ale->params.ale_entries);
-
 	writel_relaxed(idx, ale->params.ale_regs + ALE_TABLE_CONTROL);
 
 	for (i = 0; i < ALE_ENTRY_WORDS; i++)
 		ale_entry[i] = readl_relaxed(ale->params.ale_regs +
 					     ALE_TABLE + 4 * i);
+}
 
-	return idx;
+/* Returns idx, or -EIO if the entry could not be read reliably */
+static int cpsw_ale_read(struct cpsw_ale *ale, int idx, u32 *ale_entry)
+{
+	u32 prev[ALE_ENTRY_WORDS];
+	int tries;
+
+	WARN_ON(idx > ale->params.ale_entries);
+
+	if (!(ale->features & CPSW_ALE_F_TBL_READ_VERIFY)) {
+		cpsw_ale_read_entry(ale, idx, ale_entry);
+		return idx;
+	}
+
+	for (tries = 0; tries < ALE_TABLE_READ_RETRIES; tries++) {
+		cpsw_ale_read_entry(ale, idx, prev);
+		cpsw_ale_read_entry(ale, idx, ale_entry);
+		if (!memcmp(prev, ale_entry, sizeof(prev)))
+			return idx;
+	}
+
+	dev_warn_ratelimited(ale->params.dev,
+			     "ALE table read of entry %d did not stabilize\n",
+			     idx);
+
+	return -EIO;
 }
 
 static int cpsw_ale_write(struct cpsw_ale *ale, int idx, u32 *ale_entry)
@@ -378,7 +410,8 @@ static int cpsw_ale_match_addr(struct cpsw_ale *ale, const u8 *addr, u16 vid)
 	for (idx = 0; idx < ale->params.ale_entries; idx++) {
 		u8 entry_addr[6];
 
-		cpsw_ale_read(ale, idx, ale_entry);
+		if (cpsw_ale_read(ale, idx, ale_entry) < 0)
+			return -EIO;
 		type = cpsw_ale_get_entry_type(ale_entry);
 		if (type != ALE_TYPE_ADDR && type != ALE_TYPE_VLAN_ADDR)
 			continue;
@@ -397,7 +430,8 @@ static int cpsw_ale_match_vlan(struct cpsw_ale *ale, u16 vid)
 	int type, idx;
 
 	for (idx = 0; idx < ale->params.ale_entries; idx++) {
-		cpsw_ale_read(ale, idx, ale_entry);
+		if (cpsw_ale_read(ale, idx, ale_entry) < 0)
+			return -EIO;
 		type = cpsw_ale_get_entry_type(ale_entry);
 		if (type != ALE_TYPE_VLAN)
 			continue;
@@ -413,7 +447,8 @@ static int cpsw_ale_match_free(struct cpsw_ale *ale)
 	int type, idx;
 
 	for (idx = 0; idx < ale->params.ale_entries; idx++) {
-		cpsw_ale_read(ale, idx, ale_entry);
+		if (cpsw_ale_read(ale, idx, ale_entry) < 0)
+			continue;
 		type = cpsw_ale_get_entry_type(ale_entry);
 		if (type == ALE_TYPE_FREE)
 			return idx;
@@ -427,7 +462,8 @@ static int cpsw_ale_find_ageable(struct cpsw_ale *ale)
 	int type, idx;
 
 	for (idx = 0; idx < ale->params.ale_entries; idx++) {
-		cpsw_ale_read(ale, idx, ale_entry);
+		if (cpsw_ale_read(ale, idx, ale_entry) < 0)
+			continue;
 		type = cpsw_ale_get_entry_type(ale_entry);
 		if (type != ALE_TYPE_ADDR && type != ALE_TYPE_VLAN_ADDR)
 			continue;
@@ -466,7 +502,8 @@ int cpsw_ale_flush_multicast(struct cpsw_ale *ale, int port_mask, int vid)
 
 	spin_lock_bh(&ale->lock);
 	for (idx = 0; idx < ale->params.ale_entries; idx++) {
-		cpsw_ale_read(ale, idx, ale_entry);
+		if (cpsw_ale_read(ale, idx, ale_entry) < 0)
+			continue;
 		ret = cpsw_ale_get_entry_type(ale_entry);
 		if (ret != ALE_TYPE_ADDR && ret != ALE_TYPE_VLAN_ADDR)
 			continue;
@@ -524,6 +561,10 @@ int cpsw_ale_add_ucast(struct cpsw_ale *ale, const u8 *addr, int port,
 
 	spin_lock_bh(&ale->lock);
 	idx = cpsw_ale_match_addr(ale, addr, (flags & ALE_VLAN) ? vid : 0);
+	if (idx == -EIO) {
+		spin_unlock_bh(&ale->lock);
+		return -EIO;
+	}
 	if (idx < 0)
 		idx = cpsw_ale_match_free(ale);
 	if (idx < 0)
@@ -549,7 +590,7 @@ int cpsw_ale_del_ucast(struct cpsw_ale *ale, const u8 *addr, int port,
 	idx = cpsw_ale_match_addr(ale, addr, (flags & ALE_VLAN) ? vid : 0);
 	if (idx < 0) {
 		spin_unlock_bh(&ale->lock);
-		return -ENOENT;
+		return idx;
 	}
 
 	cpsw_ale_set_entry_type(ale_entry, ALE_TYPE_FREE);
@@ -567,8 +608,14 @@ int cpsw_ale_add_mcast(struct cpsw_ale *ale, const u8 *addr, int port_mask,
 
 	spin_lock_bh(&ale->lock);
 	idx = cpsw_ale_match_addr(ale, addr, (flags & ALE_VLAN) ? vid : 0);
-	if (idx >= 0)
-		cpsw_ale_read(ale, idx, ale_entry);
+	if (idx == -EIO) {
+		spin_unlock_bh(&ale->lock);
+		return -EIO;
+	}
+	if (idx >= 0 && cpsw_ale_read(ale, idx, ale_entry) < 0) {
+		spin_unlock_bh(&ale->lock);
+		return -EIO;
+	}
 
 	cpsw_ale_set_vlan_entry_type(ale_entry, flags, vid);
 
@@ -608,10 +655,13 @@ int cpsw_ale_del_mcast(struct cpsw_ale *ale, const u8 *addr, int port_mask,
 	idx = cpsw_ale_match_addr(ale, addr, (flags & ALE_VLAN) ? vid : 0);
 	if (idx < 0) {
 		spin_unlock_bh(&ale->lock);
-		return -ENOENT;
+		return idx;
 	}
 
-	cpsw_ale_read(ale, idx, ale_entry);
+	if (cpsw_ale_read(ale, idx, ale_entry) < 0) {
+		spin_unlock_bh(&ale->lock);
+		return -EIO;
+	}
 
 	if (port_mask) {
 		mcast_members = cpsw_ale_get_port_mask(ale_entry,
@@ -667,8 +717,10 @@ static int __cpsw_ale_add_vlan(struct cpsw_ale *ale, u16 vid, int port_mask,
 	int idx;
 
 	idx = cpsw_ale_match_vlan(ale, vid);
-	if (idx >= 0)
-		cpsw_ale_read(ale, idx, ale_entry);
+	if (idx == -EIO)
+		return -EIO;
+	if (idx >= 0 && cpsw_ale_read(ale, idx, ale_entry) < 0)
+		return -EIO;
 
 	cpsw_ale_set_entry_type(ale_entry, ALE_TYPE_VLAN);
 	cpsw_ale_set_vlan_id(ale_entry, vid);
@@ -763,10 +815,13 @@ int cpsw_ale_vlan_del_modify(struct cpsw_ale *ale, u16 vid, int port_mask)
 	idx = cpsw_ale_match_vlan(ale, vid);
 	if (idx < 0) {
 		spin_unlock_bh(&ale->lock);
-		return -ENOENT;
+		return idx;
 	}
 
-	cpsw_ale_read(ale, idx, ale_entry);
+	if (cpsw_ale_read(ale, idx, ale_entry) < 0) {
+		spin_unlock_bh(&ale->lock);
+		return -EIO;
+	}
 
 	cpsw_ale_vlan_del_modify_int(ale, ale_entry, vid, port_mask);
 	cpsw_ale_write(ale, idx, ale_entry);
@@ -785,10 +840,13 @@ int cpsw_ale_del_vlan(struct cpsw_ale *ale, u16 vid, int port_mask)
 	idx = cpsw_ale_match_vlan(ale, vid);
 	if (idx < 0) {
 		spin_unlock_bh(&ale->lock);
-		return -ENOENT;
+		return idx;
 	}
 
-	cpsw_ale_read(ale, idx, ale_entry);
+	if (cpsw_ale_read(ale, idx, ale_entry) < 0) {
+		spin_unlock_bh(&ale->lock);
+		return -EIO;
+	}
 
 	/* if !port_mask - force remove VLAN (legacy).
 	 * Check if there are other VLAN members ports
@@ -825,8 +883,14 @@ int cpsw_ale_vlan_add_modify(struct cpsw_ale *ale, u16 vid, int port_mask,
 
 	spin_lock_bh(&ale->lock);
 	idx = cpsw_ale_match_vlan(ale, vid);
-	if (idx >= 0)
-		cpsw_ale_read(ale, idx, ale_entry);
+	if (idx == -EIO) {
+		spin_unlock_bh(&ale->lock);
+		return -EIO;
+	}
+	if (idx >= 0 && cpsw_ale_read(ale, idx, ale_entry) < 0) {
+		spin_unlock_bh(&ale->lock);
+		return -EIO;
+	}
 
 	vlan_members = cpsw_ale_vlan_get_fld(ale, ale_entry,
 					     ALE_ENT_VID_MEMBER_LIST);
@@ -866,7 +930,8 @@ void cpsw_ale_set_unreg_mcast(struct cpsw_ale *ale, int unreg_mcast_mask,
 
 	spin_lock_bh(&ale->lock);
 	for (idx = 0; idx < ale->params.ale_entries; idx++) {
-		cpsw_ale_read(ale, idx, ale_entry);
+		if (cpsw_ale_read(ale, idx, ale_entry) < 0)
+			continue;
 		type = cpsw_ale_get_entry_type(ale_entry);
 		if (type != ALE_TYPE_VLAN)
 			continue;
@@ -932,7 +997,8 @@ void cpsw_ale_set_allmulti(struct cpsw_ale *ale, int allmulti, int port)
 	for (idx = 0; idx < ale->params.ale_entries; idx++) {
 		int vlan_members;
 
-		cpsw_ale_read(ale, idx, ale_entry);
+		if (cpsw_ale_read(ale, idx, ale_entry) < 0)
+			continue;
 		type = cpsw_ale_get_entry_type(ale_entry);
 		if (type != ALE_TYPE_VLAN)
 			continue;
@@ -1518,7 +1584,8 @@ static const struct cpsw_ale_dev_id cpsw_ale_id_match[] = {
 	},
 	{
 		.dev_id = "am64-cpswxg",
-		.features = CPSW_ALE_F_STATUS_REG | CPSW_ALE_F_HW_AUTOAGING,
+		.features = CPSW_ALE_F_STATUS_REG | CPSW_ALE_F_HW_AUTOAGING |
+			    CPSW_ALE_F_TBL_READ_VERIFY,
 		.reg_fields = ale_fields_cpsw_nu,
 		.num_fields = ARRAY_SIZE(ale_fields_cpsw_nu),
 		.vlan_entry_tbl = vlan_entry_k3_cpswxg,
@@ -1685,16 +1752,20 @@ struct cpsw_ale *cpsw_ale_create(struct cpsw_ale_params *params)
 }
 EXPORT_SYMBOL_GPL(cpsw_ale_create);
 
-void cpsw_ale_dump(struct cpsw_ale *ale, u32 *data)
+/* Returns -EIO if an entry could not be read reliably */
+int cpsw_ale_dump(struct cpsw_ale *ale, u32 *data)
 {
-	int i;
+	int i, ret = 0;
 
 	spin_lock_bh(&ale->lock);
 	for (i = 0; i < ale->params.ale_entries; i++) {
-		cpsw_ale_read(ale, i, data);
+		if (cpsw_ale_read(ale, i, data) < 0)
+			ret = -EIO;
 		data += ALE_ENTRY_WORDS;
 	}
 	spin_unlock_bh(&ale->lock);
+
+	return ret;
 }
 EXPORT_SYMBOL_GPL(cpsw_ale_dump);
 
diff --git a/drivers/net/ethernet/ti/cpsw_ale.h b/drivers/net/ethernet/ti/cpsw_ale.h
index 28c1fa8e38a3..9d66d79677e0 100644
--- a/drivers/net/ethernet/ti/cpsw_ale.h
+++ b/drivers/net/ethernet/ti/cpsw_ale.h
@@ -186,7 +186,7 @@ int cpsw_ale_rx_ratelimit_mc(struct cpsw_ale *ale, int port, unsigned int rateli
 int cpsw_ale_control_get(struct cpsw_ale *ale, int port, int control);
 int cpsw_ale_control_set(struct cpsw_ale *ale, int port,
 			 int control, int value);
-void cpsw_ale_dump(struct cpsw_ale *ale, u32 *data);
+int cpsw_ale_dump(struct cpsw_ale *ale, u32 *data);
 void cpsw_ale_restore(struct cpsw_ale *ale, u32 *data);
 u32 cpsw_ale_get_num_entries(struct cpsw_ale *ale);
 

-- 
2.34.1

