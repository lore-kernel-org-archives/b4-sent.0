From: Daejun Park <daejun7.park@samsung.com>
Date: Wed, 23 Dec 2026 16:06:33 +0900
Subject: [PATCH] f2fs: fix overflow in the background GC limits
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-f2fs-gc-limit-v1-1-1682f4d679ab@samsung.com>
X-B4-Tracking: v=1; b=H4sIAPhyK2sC/x3MQQqAIBBA0avErBvIkVx0lWhROtpAWWhEIN09a
 fkW/xfInIQzDE2BxLdkOWKFahuw6xwDo7hqoI6MItLoyWcMFjfZ5UJH2iw0L9xrgtqcib08/2+
 c3vcDRjNbh18AAAA=
To: Jaegeuk Kim <jaegeuk@kernel.org>, Chao Yu <chao@kernel.org>
Cc: linux-f2fs-devel@lists.sourceforge.net, linux-kernel@vger.kernel.org, 
 pdaejun@gmail.com, Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798009592; l=1882;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=dd3vMgmn/xnntZ2je4khoN9rI13TV3oHhywEciYzLGo=;
 b=5few2OZ0N5fMiM4ZWu10b8i8zQfJaWEuVV8HVZej+HsKQsl5ppgG9mFiiTECrw5Q1IJ/doJKR
 Yz2s6wPcE7RBKpauZ0kRb46djp05z4q8UTeCK+ehD7y94WUaHg0//Wb
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

limit_invalid_user_blocks() and limit_free_user_blocks() take 40% of a
block count. The product is computed in block_t, which is u32, and only
the result is cast to long. With 4 KiB blocks it wraps above about
410 GiB.

On a 1 TiB volume the first limit drops from 40% to about 8%, and the GC
thread can wake up too often. When the second limit wraps, the thread
can sleep too long even though there is a lot to reclaim.

Do the multiplication in 64 bits.

Fixes: a9841c4dbbdd ("f2fs: align data types between on-disk and in-memory block addresses")
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
wait_ms chosen by the first background GC pass on a 1 TiB volume:

  34% of user blocks not valid: 30000 before, 60000 after
  44% of user blocks not valid: 60000 before, 30000 after

Tested in a QEMU guest on a memory-backed null_blk with the default GC
sleep times.
---
 fs/f2fs/gc.h | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/fs/f2fs/gc.h b/fs/f2fs/gc.h
index b015742fb..fdb4eda79 100644
--- a/fs/f2fs/gc.h
+++ b/fs/f2fs/gc.h
@@ -109,12 +109,12 @@ static inline block_t free_user_blocks(struct f2fs_sb_info *sbi)
 
 static inline block_t limit_invalid_user_blocks(block_t user_block_count)
 {
-	return (long)(user_block_count * LIMIT_INVALID_BLOCK) / 100;
+	return div_u64((u64)user_block_count * LIMIT_INVALID_BLOCK, 100);
 }
 
 static inline block_t limit_free_user_blocks(block_t reclaimable_user_blocks)
 {
-	return (long)(reclaimable_user_blocks * LIMIT_FREE_BLOCK) / 100;
+	return div_u64((u64)reclaimable_user_blocks * LIMIT_FREE_BLOCK, 100);
 }
 
 static inline void increase_sleep_time(struct f2fs_gc_kthread *gc_th,

---
base-commit: 7b9e3243d8c3b553e14c283d111f274308f8975a
change-id: 20261223-f2fs-gc-limit-d236b2abe532

Best regards,
-- 
Daejun Park <daejun7.park@samsung.com>

