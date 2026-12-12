From: Christopher Lusk <clusk@northecho.dev>
Date: Sat, 12 Dec 2026 08:58:04 -0500
Subject: [PATCH RFC v4 2/3] ntfs3, ntfs: extend the initialized size with
 iomap_zero_range_killable()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-b4-ext4-eintr-v4-2-08bf52277046@northecho.dev>
References: <20261212-b4-ext4-eintr-v4-0-08bf52277046@northecho.dev>
In-Reply-To: <20261212-b4-ext4-eintr-v4-0-08bf52277046@northecho.dev>
To: Christian Brauner <brauner@kernel.org>, Theodore Ts'o <tytso@mit.edu>, 
 Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Konstantin Komarov <almaz.alexandrovich@paragon-software.com>
Cc: Christoph Hellwig <hch@infradead.org>, Michal Hocko <mhocko@suse.com>, 
 Andreas Dilger <adilger.kernel@dilger.ca>, 
 Baokun Li <libaokun@linux.alibaba.com>, Jan Kara <jack@suse.cz>, 
 Ojaswin Mujoo <ojaswin@linux.ibm.com>, 
 "Ritesh Harjani (IBM)" <ritesh.list@gmail.com>, 
 Zhang Yi <yi.zhang@huawei.com>, Carlos Maiolino <cem@kernel.org>, 
 Andreas Gruenbacher <agruenba@redhat.com>, 
 Sungjong Seo <sj1557.seo@samsung.com>, Yuezhang Mo <yuezhang.mo@sony.com>, 
 Zhan Xusheng <zhanxusheng1024@gmail.com>, linux-ext4@vger.kernel.org, 
 linux-xfs@vger.kernel.org, linux-fsdevel@vger.kernel.org, 
 linux-mm@kvack.org, gfs2@lists.linux.dev, ntfs3@lists.linux.dev, 
 ntfs@lists.linux.dev, exfat@lists.linux.dev, 
 Sashiko <sashiko-bot@kernel.org>, Christopher Lusk <clusk@northecho.dev>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797083892; l=2023;
 i=clusk@northecho.dev; s=20261128; h=from:subject:message-id;
 bh=FzELzQKBDZsOY5b5AQRY9NfJmo0lI19eTh6BvNlNgNQ=;
 b=B9rErLeS8SPhiG4wCP4Glyej2jpRCytEQ1O4VEb26rTYBxG0vNBa2XlGkowFvNuuZUw7XmSIQ
 8XwW0enWhbCD4sg/5CV7VpVl+DEK28qnwN+sfVAlPVCrV6UhWPxpLRH
X-Developer-Key: i=clusk@northecho.dev; a=ed25519;
 pk=ZM3GLuxrIQN40dt+s1cLwHjpuFeiMfiEYnQ/qyYhVGo=
X-Endpoint-Received: by B4 Relay for clusk@northecho.dev/20261128 with auth_id=1681
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ntfs3's ntfs_extend_initialized_size() and ntfs's
__ntfs_extend_initialized_size() zero from the initialized size up to
a write or mmap past it. Where the blocks are allocated, iomap zeroes
all of them, and the range is as large as the user makes it; from mmap
this runs under mmap_write_lock.

Use the killable variant so that this zeroing still stops for a fatal
signal after the next patch. No functional change on its own.

Reported-by: Sashiko <sashiko-bot@kernel.org>
Closes: https://sashiko.dev/#/patchset/20261209-b4-ext4-eintr-v3-1-9257e6d3c8ef@northecho.dev?part=1
Signed-off-by: Christopher Lusk <clusk@northecho.dev>
---
 fs/ntfs/inode.c | 8 ++++----
 fs/ntfs3/file.c | 5 +++--
 2 files changed, 7 insertions(+), 6 deletions(-)

diff --git a/fs/ntfs/inode.c b/fs/ntfs/inode.c
index b799e6668a69..9a66b22882c7 100644
--- a/fs/ntfs/inode.c
+++ b/fs/ntfs/inode.c
@@ -2594,10 +2594,10 @@ static int __ntfs_extend_initialized_size(struct inode *vi,
 		truncate_pagecache_range(vi, old_init_size, clear_size - 1);
 
 		if (old_init_size < offset) {
-			err = iomap_zero_range(vi, old_init_size,
-					       offset - old_init_size,
-					       NULL, ntfs_seek_iomap_next,
-					       &ntfs_iomap_folio_ops, NULL);
+			err = iomap_zero_range_killable(vi, old_init_size,
+					offset - old_init_size,
+					NULL, ntfs_seek_iomap_next,
+					&ntfs_iomap_folio_ops, NULL);
 			if (err)
 				goto out;
 		}
diff --git a/fs/ntfs3/file.c b/fs/ntfs3/file.c
index 6c84a3e1c7fe..9866c2e1b055 100644
--- a/fs/ntfs3/file.c
+++ b/fs/ntfs3/file.c
@@ -318,8 +318,9 @@ static int ntfs_extend_initialized_size(struct file *file,
 		return 0;
 	}
 
-	err = iomap_zero_range(inode, valid, new_valid - valid, NULL,
-			       ntfs_iomap_next, &ntfs_iomap_folio_ops, NULL);
+	err = iomap_zero_range_killable(inode, valid, new_valid - valid, NULL,
+					ntfs_iomap_next, &ntfs_iomap_folio_ops,
+					NULL);
 	if (err) {
 		ni->i_valid = valid;
 		ntfs_inode_warn(inode,

-- 
2.56.1

