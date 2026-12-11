From: Mohammadreza Hendiani <reza@hendiani.de>
Date: Fri, 11 Dec 2026 15:01:50 +0100
Subject: [PATCH v2] HID: Intel-thc-hid: Intel-thc: Copy every page of a
 read DMA frame
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-sp9-101-thc-sg-copy-v2-1-760842325c8d@hendiani.de>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32NSw6DMAwFr4K8rqs45VNY9R4VC0gc4k1ACUJFi
 Ls35QBdzkhv3gGJo3CCrjgg8iZJ5pBB3wowfggTo9jMoJWuSasnpqVFUoSrN5gmNPOyY6PKB43
 OGMc15OUS2cnnqr77zF7SOsf9OtnoZ//3NkLC0dmmUm1Tj2X18hysDEHulqE/z/MLxcczZLgAA
 AA=
X-Change-ID: 20261208-sp9-101-thc-sg-copy-70431bfccfe6
To: Even Xu <even.xu@intel.com>, Xinpeng Sun <xinpeng.sun@intel.com>, 
 Jiri Kosina <jikos@kernel.org>, Benjamin Tissoires <bentiss@kernel.org>
Cc: linux-input@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Mohammadreza Hendiani <reza@hendiani.de>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796997735; l=5186;
 i=reza@hendiani.de; s=20261208; h=from:subject:message-id;
 bh=uR6EELXTlTrDe6eXeUtm93L3IOt08vymLV7zMAeWgU8=;
 b=L8Wq2EljeJqdNQaJs588efXKl7jVHtG72E2KJt+UWRUjbTnVi0mPaCYDgIPFBYJ1bM7SGwxFn
 oNwD4wqVzHuCzVtm9/q77+Q9Q7NZ/WdcS0nAgIyjjTrCP3MSmWoZvQu
X-Developer-Key: i=reza@hendiani.de; a=ed25519;
 pk=Lr9XL4yor4Ft3kccyRWh4OOCBvUgoohhGf7yQ5DPw+U=
X-Endpoint-Received: by B4 Relay for reza@hendiani.de/20261208 with auth_id=1808
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

read_dma_buffer() passes the number of PRD entries a frame used, as
returned by calc_message_len(), to sg_copy_to_buffer() as the number of
scatterlist entries to copy from. The PRD entries are built from the DMA
segments of the mapped list, while the list has one entry per page. With
an IOMMU, dma_map_sg() may merge pages into one segment, so a frame that
ends in the first PRD entry can span several pages. Only the first page
is then copied, the read fails with "Copied 4096 bytes instead of
requested ...", and the frame is dropped. Frames of up to one page are
not affected. This was seen with the frames of the IPTS mode that is
under review on linux-input; no report for the quickspi or quicki2c
drivers is known.

Copy from all pages of the list instead; mes_len bounds the copy, and
max_packet_size bounds mes_len. calc_message_len() then no longer needs
to return the number of PRD entries; drop that output.

Commit 0e13150c1a13 ("HID: Intel-thc-hid: Intel-thc: fix dma_unmap_sg()
nents value") fixed the same mix-up of pages and segments for the unmap.

Fixes: a688404b2e20 ("HID: intel-thc-hid: intel-thc: Add THC DMA interfaces")
Signed-off-by: Mohammadreza Hendiani <reza@hendiani.de>
---
Found while testing the IPTS mode that is under review on linux-input
(intel-ipts v11), whose frames can be larger than one page. The quickspi
and quicki2c paths read through the same function, so they are affected
whenever a frame is larger than 4 KiB and the IOMMU merged the pages.

Tool use (Documentation/process/generated-content.rst): Claude Code
with Claude Opus 5.5 traced the "Copied 4096 bytes instead of requested"
error to this line, wrote the change and the commit message, searched
intel-thc-hid for the same mix-up of pages and DMA segments (the other
users are correct: the PRD fill walks the segments, the unmap and the
TX copy use the page count), and ran checkpatch and W=1 builds with gcc,
clang and sparse.

I tested this on my Surface Pro 9 together with the intel-ipts v11
series. Without this patch, using the pen dropped frames with
"Copied 4096 bytes instead of requested 4404". With the patch, the
error is gone: touch and pen work, also tested after ten suspend and
resume cycles.

Written with the help of an AI coding assistant (Claude Code).
I reviewed the change and tested it myself.
---
Changes in v2:
- Drop the PRD entry count that calc_message_len() returned through a
  pointer: nothing reads it after this change (Sashiko review).
- Reword the code comment, which named that count.
- Sashiko also noted that read_dma_buffer() and write_dma_buffer() have
  no dma_sync_sg_for_cpu() or dma_sync_sg_for_device() calls. That is
  older than this patch and is not changed here
- Link to v1: https://lore.kernel.org/r/20261208-sp9-101-thc-sg-copy-v1-1-bfd750976b45@hendiani.de
---
 drivers/hid/intel-thc-hid/intel-thc/intel-thc-dma.c | 15 +++++++++------
 1 file changed, 9 insertions(+), 6 deletions(-)

diff --git a/drivers/hid/intel-thc-hid/intel-thc/intel-thc-dma.c b/drivers/hid/intel-thc-hid/intel-thc/intel-thc-dma.c
index c80ef8c2057..de5325192a5 100644
--- a/drivers/hid/intel-thc-hid/intel-thc/intel-thc-dma.c
+++ b/drivers/hid/intel-thc-hid/intel-thc/intel-thc-dma.c
@@ -456,7 +456,7 @@ static int calc_prd_entries_num(struct thc_prd_table *prd_tbl,
 	return 0;
 }
 
-static size_t calc_message_len(struct thc_prd_table *prd_tbl, u8 *nent)
+static size_t calc_message_len(struct thc_prd_table *prd_tbl)
 {
 	size_t mes_len = 0;
 	unsigned int j;
@@ -467,8 +467,6 @@ static size_t calc_message_len(struct thc_prd_table *prd_tbl, u8 *nent)
 			break;
 	}
 
-	*nent = j + 1;
-
 	return mes_len;
 }
 
@@ -619,7 +617,6 @@ static int read_dma_buffer(struct thc_device *dev,
 	struct thc_prd_table *prd_tbl;
 	struct scatterlist *sg;
 	size_t mes_len, ret;
-	u8 nent;
 
 	if (prd_table_index >= read_config->prd_tbl_num) {
 		dev_err_once(dev->dev, "PRD table index %d too big\n", prd_table_index);
@@ -632,7 +629,7 @@ static int read_dma_buffer(struct thc_device *dev,
 	}
 
 	prd_tbl = &read_config->prd_tbls[prd_table_index];
-	mes_len = calc_message_len(prd_tbl, &nent);
+	mes_len = calc_message_len(prd_tbl);
 	if (mes_len > read_config->max_packet_size) {
 		dev_err(dev->dev,
 			"Message length %zu is bigger than buffer length %lu\n",
@@ -640,8 +637,14 @@ static int read_dma_buffer(struct thc_device *dev,
 		return -EMSGSIZE;
 	}
 
+	/*
+	 * The PRD entries follow the DMA segments, and with an IOMMU one
+	 * segment can span several pages of the list: walk all its pages and
+	 * let mes_len bound the copy.
+	 */
 	sg = read_config->sgls[prd_table_index];
-	ret = sg_copy_to_buffer(sg, nent, read_buff, mes_len);
+	ret = sg_copy_to_buffer(sg, read_config->sgls_nent_pages[prd_table_index],
+				read_buff, mes_len);
 	if (ret != mes_len) {
 		dev_err_once(dev->dev, "Copied %zu bytes instead of requested %zu\n",
 			     ret, mes_len);

---
base-commit: aebb7274476403040d582c61478df8f4a7bf9cd3
change-id: 20261208-sp9-101-thc-sg-copy-70431bfccfe6

Best regards,
-- 
Mohammadreza Hendiani <reza@hendiani.de>

