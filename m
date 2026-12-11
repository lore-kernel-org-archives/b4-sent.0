From: Dickson Wu <dickson.wu@certik.com>
Date: Fri, 11 Dec 2026 04:53:19 +0000
Subject: [PATCH 6.1.y] f2fs: fix incorrect FI_NO_EXTENT handling in
 __destroy_extent_node()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-f2fs-61-v1-1-116ebd509feb@certik.com>
X-B4-Tracking: v=1; b=H4sIAL6BG2sC/y2MQQrCMBAAv1L27FY3QhS/Ij0k242NSCLZKkrp3
 03U4wzDLKBSoiicugWKPKPGnCrQpgOeXLoIxrEymJ2xZIgwmKBoCVmOEvbhwGQFan0vEuLrezq
 D7al/w/DT+vBX4bldWuidCvriEk9NqaRxzvmGzW//d1jXD276LO+aAAAA
X-Change-ID: 20261211-f2fs-61-ce8ef3f7c16e
To: stable@vger.kernel.org
Cc: Yongpeng Yang <yangyongpeng@xiaomi.com>, 
 Jaegeuk Kim <jaegeuk@kernel.org>, Chao Yu <chao@kernel.org>, 
 linux-f2fs-devel@lists.sourceforge.net
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796964798; l=3631;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=BvfIJ8ba1kS4DyBotL5IoSvxaNXwongyiZec5d5CWvk=;
 b=dJvFMnadfOrxR+kYxoMUFReXaD4dADbIow/p/vKeqgbfUf0b3gZmQ6I6ZyL1JNtfiFqdGC0EX
 nuB2xXpaGXGC1AZLX7WZn69UHym6a1U/EMaOL1F3HtmxI/+fHaUrw3z
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Yongpeng Yang <yangyongpeng@xiaomi.com>

commit 1f70ddb28a3c71df124da5fa4040c808116d6bb9 upstream.

When __destroy_extent_node() sets the inode flag FI_NO_EXTENT, it does
not reset the length of the largest extent to 0 and update the inode
folio. Since modifications to the extent tree are disallowed afterward,
the cached largest extent may become stale. This can trigger the
following error in xfstests generic/388:

F2FS-fs (dm-0): sanity_check_extent_cache: inode (ino=1761) extent info [220057, 57, 6] is incorrect, run fsck to fix

In the f2fs_drop_inode path, __destroy_extent_node() does not need to
guarantee that et->node_cnt is 0, because concurrency with writeback
is expected in this path, and writeback may update the extent cache.

This patch reverts commit ed78aeebef05 ("f2fs: fix node_cnt race between
extent node destroy and writeback"), and remove the unnecessary zero
check of et->node_cnt.

Fixes: ed78aeebef05 ("f2fs: fix node_cnt race between extent node destroy and writeback")
Cc: stable@vger.kernel.org
Reported-by: Chao Yu <chao@kernel.org>
Suggested-by: Chao Yu <chao@kernel.org>
Signed-off-by: Yongpeng Yang <yangyongpeng@xiaomi.com>
Reviewed-by: Chao Yu <chao@kernel.org>
Signed-off-by: Jaegeuk Kim <jaegeuk@kernel.org>
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
Clean cherry-pick. 6.1.y has no EX_BLOCK_AGE extent tree, so one hunk
has slightly different context; the changed lines match upstream.
6.6.y, 6.12.y and 6.18.y already have this fix.

Tested on v6.1.194:
- x86_64 W=1 build of fs/f2fs/extent_cache.o, base vs patched, no
  warnings; bzImage builds for both
- boot-tested base and patched kernels under QEMU/KVM with f2fs
  built in. No f2fs image was mounted, so the extent cache paths were
  not exercised at runtime.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.
---
 fs/f2fs/extent_cache.c | 19 +++++++------------
 1 file changed, 7 insertions(+), 12 deletions(-)

diff --git a/fs/f2fs/extent_cache.c b/fs/f2fs/extent_cache.c
index b4c14efc83cd..c55d7d3305fc 100644
--- a/fs/f2fs/extent_cache.c
+++ b/fs/f2fs/extent_cache.c
@@ -76,10 +76,9 @@ static bool __may_extent_tree(struct inode *inode, enum extent_type type)
 	if (!__init_may_extent_tree(inode, type))
 		return false;
 
-	if (is_inode_flag_set(inode, FI_NO_EXTENT))
-		return false;
-
 	if (type == EX_READ) {
+		if (is_inode_flag_set(inode, FI_NO_EXTENT))
+			return false;
 		if (is_inode_flag_set(inode, FI_COMPRESSED_FILE) &&
 				 !f2fs_sb_has_readonly(F2FS_I_SB(inode)))
 			return false;
@@ -624,14 +623,10 @@ static unsigned int __destroy_extent_node(struct inode *inode,
 
 	while (atomic_read(&et->node_cnt)) {
 		write_lock(&et->lock);
-		if (!is_inode_flag_set(inode, FI_NO_EXTENT))
-			set_inode_flag(inode, FI_NO_EXTENT);
 		node_cnt += __free_extent_tree(sbi, et, nr_shrink);
 		write_unlock(&et->lock);
 	}
 
-	f2fs_bug_on(sbi, atomic_read(&et->node_cnt));
-
 	return node_cnt;
 }
 
@@ -657,12 +652,12 @@ static void __update_extent_tree_range(struct inode *inode,
 						tei->blk, 0);
 	write_lock(&et->lock);
 
-	if (is_inode_flag_set(inode, FI_NO_EXTENT)) {
-		write_unlock(&et->lock);
-		return;
-	}
-
 	if (type == EX_READ) {
+		if (is_inode_flag_set(inode, FI_NO_EXTENT)) {
+			write_unlock(&et->lock);
+			return;
+		}
+
 		prev = et->largest;
 		dei.len = 0;
 

---
base-commit: 4560fa720c48d7341a248bbd0d722db71ba6b421
change-id: 20261211-f2fs-61-ce8ef3f7c16e

Best regards,
--  
Dickson Wu <dickson.wu@certik.com>

