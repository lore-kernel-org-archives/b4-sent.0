From: Daejun Park <daejun7.park@samsung.com>
Date: Fri, 25 Dec 2026 08:30:41 +0900
Subject: [PATCH] ext4: fix setting the corrupted flags of a block group
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-mb-corrupt-bit-v1-1-f725725e9fa1@samsung.com>
X-B4-Tracking: v=1; b=H4sIACCrLWsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIyMT3dwk3eT8oqLSghLdpMwSXWMzYwPTFBNTM0NzCyWgpoKi1LTMCrC
 B0bG1tQC8tJA6YAAAAA==
To: Theodore Ts'o <tytso@mit.edu>, 
 Andreas Dilger <adilger.kernel@dilger.ca>
Cc: Baokun Li <libaokun@linux.alibaba.com>, Jan Kara <jack@suse.cz>, 
 Ojaswin Mujoo <ojaswin@linux.ibm.com>, 
 "Ritesh Harjani (IBM)" <ritesh.list@gmail.com>, 
 Zhang Yi <yi.zhang@huawei.com>, Wang Shilong <wangshilong1991@gmail.com>, 
 linux-ext4@vger.kernel.org, linux-kernel@vger.kernel.org, pdaejun@gmail.com, 
 stable@vger.kernel.org, Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798155040; l=2417;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=GuiuvlffY6sUnFfsYC0OHCOIYqvnVSpyfk5uJqalJhI=;
 b=EAM37Jek75xLs3m2XW6/BCUcARHSHxEcnwFo1D16jiZZ1mB07VZZSckh3PKdG9uVb6qrV7oUe
 2oiqE9OqLGOBOKndxV3N7bms8Rsw/wvt9jD2xo+RvS+sq83ipPoroaa
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ext4_mark_group_bitmap_corrupted() sets its flags in bb_state with
ext4_test_and_set_bit(), which is meant for on-disk bitmaps. All other
users of bb_state use the native helpers, such as test_bit().

On big-endian it sets a bit that no check reads. For example, ext4 keeps
allocating from a group in which it has found a double free.

On most architectures ext4_test_and_set_bit() is not atomic either. Two
tasks can both subtract the free count of the same group. Commit
9af0b3d12577 ("ext4: fix race when setting the bitmap corrupted flag")
was meant to prevent this. The helper can also undo a concurrent change
of another flag, such as EXT4_GROUP_INFO_NEED_INIT_BIT.

Use test_and_set_bit().

Fixes: 9af0b3d12577 ("ext4: fix race when setting the bitmap corrupted flag")
Cc: stable@vger.kernel.org
Suggested-by: Zhang Yi <yi.zhang@huawei.com>
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
On s390x under QEMU, 12 ext4 KUnit tests fail without this patch and all
pass with it. On x86_64 they pass either way. Stress tests on x86_64 with
4 CPUs hit both races without the patch, and neither with it.

Zhang Yi sent the same fix for the free count race in 2018:
https://lore.kernel.org/1545297741-49408-1-git-send-email-yi.zhang@huawei.com
---
 fs/ext4/super.c | 8 ++++----
 1 file changed, 4 insertions(+), 4 deletions(-)

diff --git a/fs/ext4/super.c b/fs/ext4/super.c
index 880f664d6c..434ed50d95 100644
--- a/fs/ext4/super.c
+++ b/fs/ext4/super.c
@@ -1167,16 +1167,16 @@ void ext4_mark_group_bitmap_corrupted(struct super_block *sb,
 	if (!grp || !gdp)
 		return;
 	if (flags & EXT4_GROUP_INFO_BBITMAP_CORRUPT) {
-		ret = ext4_test_and_set_bit(EXT4_GROUP_INFO_BBITMAP_CORRUPT_BIT,
-					    &grp->bb_state);
+		ret = test_and_set_bit(EXT4_GROUP_INFO_BBITMAP_CORRUPT_BIT,
+				       &grp->bb_state);
 		if (!ret)
 			percpu_counter_sub(&sbi->s_freeclusters_counter,
 					   grp->bb_free);
 	}
 
 	if (flags & EXT4_GROUP_INFO_IBITMAP_CORRUPT) {
-		ret = ext4_test_and_set_bit(EXT4_GROUP_INFO_IBITMAP_CORRUPT_BIT,
-					    &grp->bb_state);
+		ret = test_and_set_bit(EXT4_GROUP_INFO_IBITMAP_CORRUPT_BIT,
+				       &grp->bb_state);
 		if (!ret && gdp) {
 			int count;
 

---
base-commit: aceadbccd428fb8e6593b27a3091d961f80225d1
change-id: 20261224-mb-corrupt-bit-36305d456178

Best regards,
-- 
Daejun Park <daejun7.park@samsung.com>

