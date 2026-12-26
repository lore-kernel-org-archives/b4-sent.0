From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sat, 26 Dec 2026 11:47:32 +0000
Subject: [PATCH 2/3] bus: mhi: host: Fix doorbell offset bounds checks in
 mhi_init_mmio()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-bus-mhi-host-bounds-v1-2-d08d61eb9237@gmail.com>
References: <20261226-bus-mhi-host-bounds-v1-0-d08d61eb9237@gmail.com>
In-Reply-To: <20261226-bus-mhi-host-bounds-v1-0-d08d61eb9237@gmail.com>
To: mani@kernel.org
Cc: linux-kernel@vger.kernel.org, jeff.hugo@oss.qualcomm.com, 
 linux-arm-msm@vger.kernel.org, mhi@lists.linux.dev
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285650; l=4503;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=f/0ZlGtpsqqR16DL3oXMqrMup4+q6xOyGFxNC2PnQ60=;
 b=7wglFWNHQ++khY51rnMmH2vfjR2Zyx+z6ZZHJdkRfA3Gr3qQbKjh9zUVnRM6dDc/sg3BiY74G
 oGWIQB+yXubCvmxQLv0B75dP74Go3eN2cQFw7Kv3J9BUr68vyX/yYS3
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The CHDBOFF and ERDBOFF range checks in mhi_init_mmio() have several
issues:

1. Both subtract the required table size from mhi_cntrl->reg_len without
   checking that reg_len is large enough, causing unsigned underflow
   (and bogus limit values in dev_err()) when reg_len is smaller than
   the doorbell region.
2. CHDBOFF reserves only 8 * MHI_DEV_WAKE_DB bytes, missing the 8 bytes
   written to mhi_cntrl->wake_db itself (at index MHI_DEV_WAKE_DB = 127)
   by mhi_write_db(), which accesses offsets +0 and +4. A value such as
   reg_len - 8 * 127 - 4 passes the check and writes past reg_len. It
   also does not cover channel doorbells beyond index 127 if max_chan
   exceeds MHI_DEV_WAKE_DB + 1.
3. Both checks use >= instead of >, rejecting a valid exact-fit offset
   where val == reg_len - db_size.
4. 8 * mhi_cntrl->total_ev_rings performs 32-bit unsigned multiplication
   before widening to size_t.
5. Both doorbell setup loops increment the 32-bit u32 val directly by 8.
   When reg_len exceeds 4 GiB and val is close to U32_MAX, val += 8 wraps
   around instead of advancing past base + val.

Compute db_size in u64 using 8ULL, cover max(max_chan,
MHI_DEV_WAKE_DB + 1) slots for CHDBOFF, verify db_size <= reg_len
before subtracting, allow the exact-fit boundary with >, and walk the
channel and event ring doorbell registers with a void __iomem *db_addr
cursor instead of mutating u32 val.

All four in-tree MHI host drivers (pci_generic, ath11k, ath12k/wifi7,
and qaic) use max_channels <= 128, so the stricter CHDBOFF size does
not affect existing hardware configurations.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 drivers/bus/mhi/host/init.c | 30 ++++++++++++++++++++----------
 1 file changed, 20 insertions(+), 10 deletions(-)

diff --git a/drivers/bus/mhi/host/init.c b/drivers/bus/mhi/host/init.c
index 9e04362..2224f33 100644
--- a/drivers/bus/mhi/host/init.c
+++ b/drivers/bus/mhi/host/init.c
@@ -468,10 +468,12 @@ error_alloc_chan_ctxt:
 int mhi_init_mmio(struct mhi_controller *mhi_cntrl)
 {
 	u32 val;
+	u64 db_size;
 	int i, ret;
 	struct mhi_chan *mhi_chan;
 	struct mhi_event *mhi_event;
 	void __iomem *base = mhi_cntrl->regs;
+	void __iomem *db_addr;
 	struct device *dev = &mhi_cntrl->mhi_dev->dev;
 	struct {
 		u32 offset;
@@ -543,9 +545,12 @@ int mhi_init_mmio(struct mhi_controller *mhi_cntrl)
 	if (ret)
 		return ret;
 
-	if (val >= mhi_cntrl->reg_len - (8 * MHI_DEV_WAKE_DB)) {
-		dev_err(dev, "CHDB offset: 0x%x is out of range: 0x%zx\n",
-			val, mhi_cntrl->reg_len - (8 * MHI_DEV_WAKE_DB));
+	db_size = 8ULL * max_t(u32, mhi_cntrl->max_chan, MHI_DEV_WAKE_DB + 1);
+	if (db_size > mhi_cntrl->reg_len ||
+	    val > mhi_cntrl->reg_len - db_size) {
+		dev_err(dev,
+			"CHDB offset: 0x%x out of range (size: 0x%llx, reg_len: 0x%zx)\n",
+			val, db_size, mhi_cntrl->reg_len);
 		return -ERANGE;
 	}
 
@@ -555,8 +560,9 @@ int mhi_init_mmio(struct mhi_controller *mhi_cntrl)
 
 	/* Setup channel db address for each channel in tre_ring */
 	mhi_chan = mhi_cntrl->mhi_chan;
-	for (i = 0; i < mhi_cntrl->max_chan; i++, val += 8, mhi_chan++)
-		mhi_chan->tre_ring.db_addr = base + val;
+	db_addr = base + val;
+	for (i = 0; i < mhi_cntrl->max_chan; i++, db_addr += 8, mhi_chan++)
+		mhi_chan->tre_ring.db_addr = db_addr;
 
 	/* Read event ring db offset */
 	ret = mhi_read_reg(mhi_cntrl, base, ERDBOFF, &val);
@@ -565,19 +571,23 @@ int mhi_init_mmio(struct mhi_controller *mhi_cntrl)
 		return -EIO;
 	}
 
-	if (val >= mhi_cntrl->reg_len - (8 * mhi_cntrl->total_ev_rings)) {
-		dev_err(dev, "ERDB offset: 0x%x is out of range: 0x%zx\n",
-			val, mhi_cntrl->reg_len - (8 * mhi_cntrl->total_ev_rings));
+	db_size = 8ULL * mhi_cntrl->total_ev_rings;
+	if (db_size > mhi_cntrl->reg_len ||
+	    val > mhi_cntrl->reg_len - db_size) {
+		dev_err(dev,
+			"ERDB offset: 0x%x out of range (size: 0x%llx, reg_len: 0x%zx)\n",
+			val, db_size, mhi_cntrl->reg_len);
 		return -ERANGE;
 	}
 
 	/* Setup event db address for each ev_ring */
 	mhi_event = mhi_cntrl->mhi_event;
-	for (i = 0; i < mhi_cntrl->total_ev_rings; i++, val += 8, mhi_event++) {
+	db_addr = base + val;
+	for (i = 0; i < mhi_cntrl->total_ev_rings; i++, db_addr += 8, mhi_event++) {
 		if (mhi_event->offload_ev)
 			continue;
 
-		mhi_event->ring.db_addr = base + val;
+		mhi_event->ring.db_addr = db_addr;
 	}
 
 	/* Setup DB register for primary CMD rings */

-- 
2.98.0

