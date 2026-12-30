From: Anh Nguyen Hoang <anhnh.4work@gmail.com>
Date: Wed, 30 Dec 2026 14:06:29 +0700
Subject: [PATCH] usb: cdnsp: Fix mixed up num_sgs and num_mapped_sgs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-kbug-l1231-v1-1-ae19bb1be64b@gmail.com>
X-B4-Tracking: v=1; b=H4sIAHStNGsC/yXMQQ5AMBCF4avIrDVpS2hcRSyKKYOUtCoScXfF7
 n2L91/g0RF6qJILHB7kabURIk2gG7UdkFEfDZLLQsiMs7kNA1viFCxXmpteS1WUCPGwOTR0frG
 6+e1DO2G3vwW47wc1M79hbgAAAA==
X-Change-ID: 20261230-kbug-l1231-48a0fda2867e
To: Pawel Laszczak <pawell@cadence.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: Peter Chen <peter.chen@kernel.org>, Roger Quadros <rogerq@kernel.org>, 
 linux-usb@vger.kernel.org, stable@vger.kernel.org, 
 Anh Nguyen Hoang <anhnh.4work@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798614388; l=3306;
 i=anhnh.4work@gmail.com; s=20261210; h=from:subject:message-id;
 bh=P+m3JOnYzN91Rd80cFUDfxpFGeHQMfwoj6NBhLE7Hto=;
 b=+He/pKwOamr88uwYlwS5j0fOJVVaLZDzSaqxpPzN/DErdJG7PuiVv81+PuPfdQPqbmlnl/YeH
 VQ00163ykIBB2agSlqNStjFhbSmOH/C0sqFTX9LHz0qRR99D316l4G/
X-Developer-Key: i=anhnh.4work@gmail.com; a=ed25519;
 pk=qep3A1lIz9kbrRbJzMKJBUqwrN9O7QoQUSno6aVko3g=
X-Endpoint-Received: by B4 Relay for anhnh.4work@gmail.com/20261210 with auth_id=1820
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The queue functions walk the DMA addresses of an sg request for num_sgs
entries. When the IOMMU merges entries, they step past the last mapped
one, run off the end of the list and dereference a NULL pointer.
cdnsp_align_td() has the opposite problem: it copies from the CPU side
of the list with num_mapped_sgs, stops early and sends stale bounce
buffer data to the host.

Use num_mapped_sgs for the DMA side and num_sgs for the copy.

Found by a static analysis tool.

Fixes: 3d82904559f4 ("usb: cdnsp: cdns3 Add main part of Cadence USBSSP DRD Driver")
Fixes: 82b0417e4bfc ("usb: cdnsp: : add scatter gather support for ISOC endpoint")
Cc: stable@vger.kernel.org
Signed-off-by: Anh Nguyen Hoang <anhnh.4work@gmail.com>
---
Reproduced in an x86_64 QEMU VM with KASAN behind the emulated Intel
IOMMU, using test code as the controller and no Cadence hardware. Merged
lists gave stale bounce data on an IN request and a null-ptr-deref in
cdnsp_queue_bulk_tx() and cdnsp_queue_isoc_tx(). All three pass now.

This patch was drafted with AI assistance (Claude, claude-opus-5-6).

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/usb/cdns3/cdnsp-ring.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/usb/cdns3/cdnsp-ring.c | 12 ++++++------
 1 file changed, 6 insertions(+), 6 deletions(-)

diff --git a/drivers/usb/cdns3/cdnsp-ring.c b/drivers/usb/cdns3/cdnsp-ring.c
index 715658c981ff..f6fac5aee8fd 100644
--- a/drivers/usb/cdns3/cdnsp-ring.c
+++ b/drivers/usb/cdns3/cdnsp-ring.c
@@ -1732,7 +1732,7 @@ static unsigned int count_sg_trbs_needed(struct cdnsp_request *preq)
 
 	full_len = preq->request.length;
 
-	for_each_sg(preq->request.sg, sg, preq->request.num_sgs, i) {
+	for_each_sg(preq->request.sg, sg, preq->request.num_mapped_sgs, i) {
 		len = sg_dma_len(sg);
 		num_trbs += cdnsp_count_trbs(sg_dma_address(sg), len);
 		len = min(len, full_len);
@@ -1834,7 +1834,7 @@ static int cdnsp_align_td(struct cdnsp_device *pdev,
 	/* Create a max max_pkt sized bounce buffer pointed to by last trb. */
 	if (preq->direction) {
 		sg_pcopy_to_buffer(preq->request.sg,
-				   preq->request.num_mapped_sgs,
+				   preq->request.num_sgs,
 				   seg->bounce_buf, new_buff_len, enqd_len);
 		seg->bounce_dma = dma_map_single(dev, seg->bounce_buf,
 						 max_pkt, DMA_TO_DEVICE);
@@ -1887,8 +1887,8 @@ int cdnsp_queue_bulk_tx(struct cdnsp_device *pdev, struct cdnsp_request *preq)
 
 	full_len = preq->request.length;
 
-	if (preq->request.num_sgs) {
-		num_sgs = preq->request.num_sgs;
+	if (preq->request.num_mapped_sgs) {
+		num_sgs = preq->request.num_mapped_sgs;
 		sg = preq->request.sg;
 		addr = (u64)sg_dma_address(sg);
 		block_len = sg_dma_len(sg);
@@ -2242,8 +2242,8 @@ int cdnsp_queue_isoc_tx(struct cdnsp_device *pdev,
 
 	td_len = preq->request.length;
 
-	if (preq->request.num_sgs) {
-		num_sgs = preq->request.num_sgs;
+	if (preq->request.num_mapped_sgs) {
+		num_sgs = preq->request.num_mapped_sgs;
 		sg = preq->request.sg;
 		addr = (u64)sg_dma_address(sg);
 		block_len = sg_dma_len(sg);

---
base-commit: ec4bfec84a86f7dc056c3d44d7bf27e394e2c2d7
change-id: 20261230-kbug-l1231-48a0fda2867e

Best regards,
--  
Anh Nguyen Hoang <anhnh.4work@gmail.com>

