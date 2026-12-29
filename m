From: Yash Dodia <yashdodia.work@gmail.com>
Date: Tue, 29 Dec 2026 16:57:23 +0530
Subject: [PATCH] staging: most: dim2: fix DBR mask for 32-block allocations
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-staging-most-dim2-dbr-mask-v1-1-3fb549078719@gmail.com>
X-B4-Tracking: v=1; b=H4sIABuZM2sC/yXMSwoCMQwA0KsMWRuwAUW9irjoJ6lR2pGmijDM3
 a26fJu3gHFTNjhNCzR+qelcB9xmgnj1NTNqGgba0t4RHdG6z1ozltk6Ji2EKTQs3u4Yds6ziMR
 DEBjBo7Ho+5efL3/bM9w49u8I6/oBY8KkgH4AAAA=
X-Change-ID: 20261229-staging-most-dim2-dbr-mask-b51aefffc8bf
To: parthiban.veerasooran@microchip.com, gregkh@linuxfoundation.org, 
 christian.gromm@microchip.com
Cc: linux-staging@lists.linux.dev, Yash Dodia <yashdodia.work@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798543649; l=2012;
 i=yashdodia.work@gmail.com; s=20261229; h=from:subject:message-id;
 bh=v4wmVsfjhRyIexf4Wh8g5rNtGfaeyufsB5+v3Xi8FuE=;
 b=+5Mt+MYEPSljhApkpvKITIGH55O5wqutNVvEj6sjR1Iz+2Kpmdv3vH7Pqj2mFlYXZfImWf+nG
 X8wZc0tRQkuAgUU8wx1iBKopFozpDcUXqr+ZZ9/EDjRUjNDfYTFqhh7
X-Developer-Key: i=yashdodia.work@gmail.com; a=ed25519;
 pk=vnRHepKlVkbf85YE5Ezl7sOt3v1G+La7pLheK41pop8=
X-Endpoint-Received: by B4 Relay for yashdodia.work@gmail.com/20261229 with auth_id=2037
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

alloc_dbr() and free_dbr() build the allocation mask with
~((~(u32)0) << blocks).  DBR_BLOCK_SIZE is 256 and
dbr_get_mask_size() accepts sizes up to 8192 bytes, so a size
between 7937 and 8192 bytes gives blocks == 32.  Shifting a
32-bit value by 32 is undefined behaviour.  On x86 the shift
count is masked, the mask becomes zero, and alloc_dbr() can
return an offset without marking any blocks as used, so the
same DBR region can be handed out again.

Use GENMASK_U32(blocks - 1, 0), which gives 0xffffffff for
32 blocks and the same mask as before for fewer blocks.
blocks is never zero here: alloc_dbr() rejects a zero size
and free_dbr() is called with a previously allocated size.

Found by reading the DBR allocator and tracing the maximum
dbr_size accepted by dbr_get_mask_size().

Signed-off-by: Yash Dodia <yashdodia.work@gmail.com>
---
Build tested drivers/staging/most/dim2/hal.o. No hardware test.
---
 drivers/staging/most/dim2/hal.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/drivers/staging/most/dim2/hal.c b/drivers/staging/most/dim2/hal.c
index 4f137ef84..9abb1bc95 100644
--- a/drivers/staging/most/dim2/hal.c
+++ b/drivers/staging/most/dim2/hal.c
@@ -111,7 +111,7 @@ static int alloc_dbr(u16 size)
 
 	for (i = 0; i < DBR_MAP_SIZE; i++) {
 		u32 const blocks = DIV_ROUND_UP(size, DBR_BLOCK_SIZE);
-		u32 mask = ~((~(u32)0) << blocks);
+		u32 mask = GENMASK_U32(blocks - 1, 0);
 
 		do {
 			if ((g.dbr_map[i] & mask) == 0) {
@@ -131,7 +131,7 @@ static void free_dbr(int offs, int size)
 {
 	int block_idx = offs / DBR_BLOCK_SIZE;
 	u32 const blocks = DIV_ROUND_UP(size, DBR_BLOCK_SIZE);
-	u32 mask = ~((~(u32)0) << blocks);
+	u32 mask = GENMASK_U32(blocks - 1, 0);
 
 	mask <<= block_idx % 32;
 	g.dbr_map[block_idx / 32] &= ~mask;

---
base-commit: 56a798102047d888d67c291556c659daff140593
change-id: 20261229-staging-most-dim2-dbr-mask-b51aefffc8bf

Best regards,
--  
Yash Dodia <yashdodia.work@gmail.com>

