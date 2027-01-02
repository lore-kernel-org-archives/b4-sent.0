From: Subham Roy <rooney.steven9@gmail.com>
Date: Sat, 02 Jan 2027 10:36:14 +0000
Subject: [PATCH] udf: mark bitmap buffer dirty on partial preallocation
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-udf-prealloc-dirty-v1-1-d8374fd2b5e3@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x2MQQ5AMBAAvyJ7tkmtQ9VXxAFdbCJIi5DG320cJ
 5OZBJGDcIQ6SxD4kijbqlDkGQxzt06M4pWBDFlTGMLTj7gH7pZlG9BLOB50pXOqeiJbgYaqR7n
 /adO+7wePLTeOZAAAAA==
X-Change-ID: 20270102-udf-prealloc-dirty-9399102b2278
To: Jan Kara <jack@suse.cz>
Cc: linux-kernel@vger.kernel.org, Subham Roy <rooney.steven9@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798886184; l=1811;
 i=rooney.steven9@gmail.com; s=20270102; h=from:subject:message-id;
 bh=j4jhQ/BpaO4Ru5lyQrXv68s8tRshAgh0sLs27/XuM2c=;
 b=YzFrytihCZ3M1dQHMVajnU+AxcSy30jfT1FfN+DhDqd2/zQn8M2pi6amMCcOz7+R0Hi7Rqxdj
 HE07t/TsNeiDd1SnhFFk1lRZLwMsIGFnPE3zBb3Jz3M8ihEdjqTshMg
X-Developer-Key: i=rooney.steven9@gmail.com; a=ed25519;
 pk=qELTF0I+0QlvzlVwK6ohf7SLSf8QmPTlDBagaR+OSP8=
X-Endpoint-Received: by B4 Relay for rooney.steven9@gmail.com/20270102 with auth_id=2092
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In udf_bitmap_prealloc_blocks(), when an already-allocated block is
encountered inside the preallocation loop, execution jumps to the out
label, bypassing mark_buffer_dirty(bh). If at least one block was
already cleared in the current bitmap buffer, the function still
deducts alloc_count from free space and returns those blocks to the
caller without marking the buffer dirty.

If the buffer was clean, those cleared bits can be lost on cache
eviction or unmount, leaving allocated blocks marked as free in the
on-disk bitmap.

Track whether any bit was cleared in the current bitmap buffer and
call mark_buffer_dirty(bh) before jumping to out.

Signed-off-by: Subham Roy <rooney.steven9@gmail.com>
---
 fs/udf/balloc.c | 8 +++++++-
 1 file changed, 7 insertions(+), 1 deletion(-)

diff --git a/fs/udf/balloc.c b/fs/udf/balloc.c
index 94baaa8fc..92bdc70db 100644
--- a/fs/udf/balloc.c
+++ b/fs/udf/balloc.c
@@ -201,6 +201,8 @@ static int udf_bitmap_prealloc_blocks(struct super_block *sb,
 		block_count = part_len - first_block;
 
 	do {
+		bool dirty = false;
+
 		block = first_block + (sizeof(struct spaceBitmapDesc) << 3);
 		block_group = block >> (sb->s_blocksize_bits + 3);
 
@@ -212,8 +214,12 @@ static int udf_bitmap_prealloc_blocks(struct super_block *sb,
 		bit = block % (sb->s_blocksize << 3);
 
 		while (bit < (sb->s_blocksize << 3) && block_count > 0) {
-			if (!udf_clear_bit(bit, bh->b_data))
+			if (!udf_clear_bit(bit, bh->b_data)) {
+				if (dirty)
+					mark_buffer_dirty(bh);
 				goto out;
+			}
+			dirty = true;
 			block_count--;
 			alloc_count++;
 			bit++;

---
base-commit: 7fb701e686ca2395cb196a473617499557d0e56c
change-id: 20270102-udf-prealloc-dirty-9399102b2278

Best regards,
-- 
Subham Roy <rooney.steven9@gmail.com>

