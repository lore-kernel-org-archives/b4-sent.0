From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Tue, 08 Dec 2026 02:27:46 +0100
Subject: [PATCH v4] btrfs: update nbytes for every round of
 btrfs_replace_file_extents()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-btrfs-replace-extents-nbytes-v4-1-97d44bb7ceb1@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXM0QrCMAyF4VcZuTZQh2zqq4gXTZe6imQjqTIZe
 3dbd/kfDt8KxprY4NqsoPxJliYpcTo0EEYvD8Y0lIbWtd2xdT1S1mioPL98YOQls2RDoW9mw0v
 XU4yDc+TPUIhZOablz9/ue9ubnhxyNeuDvDGSegljnXY9TopSaNi2H0ut9SqhAAAA
X-Change-ID: 20261207-btrfs-replace-extents-nbytes-967bffd00ba8
To: linux-btrfs@vger.kernel.org
Cc: David Sterba <dsterba@suse.com>, Chris Mason <mason@kernel.org>, 
 Qu Wenruo <wqu@suse.com>, Filipe Manana <fdmanana@suse.com>, 
 stable@vger.kernel.org, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=3067;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=ecXUw5by5/+UIXivkhl11PH7xRDvYQc+BlBBQ63MEnw=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmzxWKHpE/p+/J9f/uyT1tGwRY9nz7rQOfv09hl1lyxvP
 /NMMLM17yhlYRDjYpAVU2Tp+H8jxCfk26dlcVp9MHNYmUCGMHBxCsBEgrYy/E/5kWT9cdkdjg0M
 1c8DsviNb30qF9y0msvrvc8RxaW16TsZGd4X7ao5dme24oGPk6KqnrRvmL+uvq4netb8hUnzr17
 xvcAIAA==
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since commit 2766ff61762c ("btrfs: update the number of bytes used by
an inode atomically"), btrfs_drop_extents() returns the dropped bytes
in drop_args.bytes_found instead of updating the inode's nbytes itself.

When btrfs_drop_extents() hits -ENOSPC on its block reserve,
btrfs_replace_file_extents() splits the work across several
transactions (rounds), but only decrements nbytes when punching a hole
or inserting an extent. If a reflink or dedupe source starts with a
hole over many destination extents, rounds that end inside the hole
insert nothing and never subtract their dropped bytes. stat() then
reports too many blocks and "btrfs check" reports "nbytes wrong".
Reflinking a source that is a hole except for its last 4 KiB over 3000
separate 4 KiB extents leaves nbytes 2801 blocks too high.

Decrement nbytes also for rounds that drop extents without inserting
one, and clear the round's count once it is accounted for, so the
insertion after the loop only subtracts what its own round dropped.

Fixes: 2766ff61762c ("btrfs: update the number of bytes used by an inode atomically")
Cc: stable@vger.kernel.org # 5.11+
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
This was patch 1 of v3 of "btrfs: fix two nbytes over-counts, do not
split COW direct writes".  The three patches of that series fix
unrelated bugs, so v4 sends them as separate submissions.

The fstests series sent after this patch adds generic/819 for it.  The
test fails without the patch at 16 KiB and 64 KiB node sizes, passes
with it, and passes on XFS.
---
Changes in v4:
- Sent on its own.  No code change from v3.
- Rebased onto for-next c1cd84c09d57.
- Link to v3: https://patch.msgid.link/20261206-btrfs-cow-dio-extent-split-v3-1-cb9e447989c9@proton.me
---
 fs/btrfs/file.c | 14 ++++++++++++++
 1 file changed, 14 insertions(+)

diff --git a/fs/btrfs/file.c b/fs/btrfs/file.c
index 7dd2a7c9a47..fe57b9d0e40 100644
--- a/fs/btrfs/file.c
+++ b/fs/btrfs/file.c
@@ -2550,7 +2550,21 @@ int btrfs_replace_file_extents(struct btrfs_inode *inode,
 			extent_info->data_len -= replace_len;
 			extent_info->data_offset += replace_len;
 			extent_info->file_offset += replace_len;
+		} else if (extent_info) {
+			/*
+			 * We only dropped extents before the start of the new
+			 * extent (a clone whose source range starts with a hole)
+			 * and inserted nothing, so decrement the inode's byte
+			 * count here, as it would not be done for this round.
+			 */
+			btrfs_update_inode_bytes(inode, 0, drop_args.bytes_found);
 		}
+		/*
+		 * The bytes dropped in this round are accounted for, so the
+		 * insertion after the loop must not decrement them again if
+		 * this was the last round.
+		 */
+		drop_args.bytes_found = 0;
 
 		/*
 		 * We are releasing our handle on the transaction, balance the

---
base-commit: c1cd84c09d572ac1c202d1b196c48bc7b1b5ca9f
change-id: 20261207-btrfs-replace-extents-nbytes-967bffd00ba8

Best regards,
--  
Ernest Borowski <ernest.borowski.git@proton.me>

