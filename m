From: Mingjie Shen <shen497@purdue.edu>
Date: Tue, 08 Dec 2026 17:20:28 -0500
Subject: [PATCH] powerpc: Pass *p rather than its type to sizeof() and
 kzalloc_obj()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-powerpc-sizeof-ptr-v1-1-16c6044f2f44@purdue.edu>
X-B4-Tracking: v=1; b=H4sIAKuCGGsC/yXMQQ6CQAxA0auQrm0CJYh6FeOCKQXrgpm0qATC3
 R11+Rb/b+BiKg6XYgOTl7rGKaM6FMD3bhoFtc8GKulYUXnCFN9iidF1lThgmg1D4J5aqs/cNZD
 DZDLo8pteb3/7MzyE5+8J9v0DLtbiq3YAAAA=
X-Change-ID: 20261208-powerpc-sizeof-ptr-bbcd27239ca5
To: Madhavan Srinivasan <maddy@linux.ibm.com>, 
 Michael Ellerman <mpe@ellerman.id.au>, Nicholas Piggin <npiggin@gmail.com>, 
 "Christophe Leroy (CS GROUP)" <chleroy@kernel.org>, 
 "Ritesh Harjani (IBM)" <ritesh.list@gmail.com>, 
 Shrikanth Hegde <sshegde@linux.ibm.com>
Cc: linuxppc-dev@lists.ozlabs.org, Mingjie Shen <shen497@purdue.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796768461; l=4411;
 i=shen497@purdue.edu; s=20261208; h=from:subject:message-id;
 bh=UllNejsd0nCuQHwJX+i+8N8XblruZbFumou5yeuPQWc=;
 b=Sr3LUndp5L9oF7CloiOetC68E7KZOeCPe7oGB8YQozOludQPOjNJ9GLqrWWgU0PglK7YsxC2x
 kuPMoNxwkt0DNRGR+oi2+ONbaC3B59cbWYSd1eWeU6wZ78vi1MvFIdy
X-Developer-Key: i=shen497@purdue.edu; a=ed25519;
 pk=rs2rPQlpawFh2T+3EKQj3jd+QRFMHIBWwdxiQd1iiCA=
X-Endpoint-Received: by B4 Relay for shen497@purdue.edu/20261208 with auth_id=1790
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit a0828cf57acc ("powerpc: Use sizeof(*foo) rather than
sizeof(struct foo)") converted one allocation in each of rack-meter.c,
pci-ioda.c and low_i2c.c, but missed other places in these files that
still name the type in sizeof() or kzalloc_obj():

- the size of the DMA buffer in rack-meter.c
- the memset() in pnv_ioda_free_pe() of pci-ioda.c
- two kzalloc_obj() calls and three memset() calls in low_i2c.c

Convert them too.

No functional change.

Signed-off-by: Mingjie Shen <shen497@purdue.edu>
---
 arch/powerpc/platforms/powermac/low_i2c.c | 10 +++++-----
 arch/powerpc/platforms/powernv/pci-ioda.c |  2 +-
 drivers/macintosh/rack-meter.c            |  6 +++---
 3 files changed, 9 insertions(+), 9 deletions(-)

diff --git a/arch/powerpc/platforms/powermac/low_i2c.c b/arch/powerpc/platforms/powermac/low_i2c.c
index a175a32a222b..c10bafb5369b 100644
--- a/arch/powerpc/platforms/powermac/low_i2c.c
+++ b/arch/powerpc/platforms/powermac/low_i2c.c
@@ -569,7 +569,7 @@ static void __init kw_i2c_add(struct pmac_i2c_host_kw *host,
 {
 	struct pmac_i2c_bus *bus;
 
-	bus = kzalloc_obj(struct pmac_i2c_bus);
+	bus = kzalloc_obj(*bus);
 	if (bus == NULL)
 		return;
 
@@ -688,7 +688,7 @@ static int pmu_i2c_xfer(struct pmac_i2c_bus *bus, u8 addrdir, int subsize,
 	init_completion(&comp);
 
 	for (retry = 0; retry < 16; retry++) {
-		memset(req, 0, sizeof(struct adb_request));
+		memset(req, 0, sizeof(*req));
 		hdr->bus = bus->channel;
 		hdr->count = len;
 
@@ -737,7 +737,7 @@ static int pmu_i2c_xfer(struct pmac_i2c_bus *bus, u8 addrdir, int subsize,
 		return -EIO;
 
 	for (retry = 0; retry < 16; retry++) {
-		memset(req, 0, sizeof(struct adb_request));
+		memset(req, 0, sizeof(*req));
 
 		/* I know that looks like a lot, slow as hell, but darwin
 		 * does it so let's be on the safe side for now
@@ -850,7 +850,7 @@ static int smu_i2c_xfer(struct pmac_i2c_bus *bus, u8 addrdir, int subsize,
 	    ((!read) && len > SMU_I2C_WRITE_MAX))
 		return -EINVAL;
 
-	memset(cmd, 0, sizeof(struct smu_i2c_cmd));
+	memset(cmd, 0, sizeof(*cmd));
 	cmd->info.bus = bus->channel;
 	cmd->info.devaddr = addrdir;
 	cmd->info.datalen = len;
@@ -1220,7 +1220,7 @@ static void* pmac_i2c_do_begin(struct pmf_function *func, struct pmf_args *args)
 	 * near OOM that need to be resolved, the allocator itself should
 	 * probably make GFP_NOIO implicit during suspend
 	 */
-	inst = kzalloc_obj(struct pmac_i2c_pf_inst);
+	inst = kzalloc_obj(*inst);
 	if (inst == NULL) {
 		pmac_i2c_close(bus);
 		return NULL;
diff --git a/arch/powerpc/platforms/powernv/pci-ioda.c b/arch/powerpc/platforms/powernv/pci-ioda.c
index 728a5610d167..472f29c62b5d 100644
--- a/arch/powerpc/platforms/powernv/pci-ioda.c
+++ b/arch/powerpc/platforms/powernv/pci-ioda.c
@@ -188,7 +188,7 @@ void pnv_ioda_free_pe(struct pnv_ioda_pe *pe)
 	unsigned int pe_num = pe->pe_number;
 
 	WARN_ON(pe->pdev);
-	memset(pe, 0, sizeof(struct pnv_ioda_pe));
+	memset(pe, 0, sizeof(*pe));
 
 	mutex_lock(&phb->ioda.pe_alloc_mutex);
 	clear_bit(pe_num, phb->ioda.pe_alloc);
diff --git a/drivers/macintosh/rack-meter.c b/drivers/macintosh/rack-meter.c
index 26cb93191ede..0afa53472482 100644
--- a/drivers/macintosh/rack-meter.c
+++ b/drivers/macintosh/rack-meter.c
@@ -450,7 +450,7 @@ static int rackmeter_probe(struct macio_dev* mdev,
 	}
 
 	rm->dma_buf_v = dma_alloc_coherent(&macio_get_pci_dev(mdev)->dev,
-					   sizeof(struct rackmeter_dma),
+					   sizeof(*rm->dma_buf_v),
 					   &rm->dma_buf_p, GFP_KERNEL);
 	if (rm->dma_buf_v == NULL) {
 		printk(KERN_ERR
@@ -506,7 +506,7 @@ static int rackmeter_probe(struct macio_dev* mdev,
 	iounmap(rm->i2s_regs);
  bail_free_dma:
 	dma_free_coherent(&macio_get_pci_dev(mdev)->dev,
-			  sizeof(struct rackmeter_dma),
+			  sizeof(*rm->dma_buf_v),
 			  rm->dma_buf_v, rm->dma_buf_p);
  bail_free_samples:
 	free_page((unsigned long)rm->ubuf);
@@ -545,7 +545,7 @@ static void rackmeter_remove(struct macio_dev *mdev)
 
 	/* Free DMA */
 	dma_free_coherent(&macio_get_pci_dev(mdev)->dev,
-			  sizeof(struct rackmeter_dma),
+			  sizeof(*rm->dma_buf_v),
 			  rm->dma_buf_v, rm->dma_buf_p);
 
 	/* Free samples */

---
base-commit: 4de38631437e16bc20879135fe09902fec1e9d59
change-id: 20261208-powerpc-sizeof-ptr-bbcd27239ca5

Best regards,
--  
Mingjie Shen <shen497@purdue.edu>

