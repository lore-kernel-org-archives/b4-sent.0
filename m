From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Tue, 22 Dec 2026 17:40:45 +0100
Subject: [PATCH v14 20/23] ntfs: count the delalloc clusters of every
 attribute extent
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-b4-ntfs-delalloc-fixes-v14-20-bd44bfa84fa7@proton.me>
References: <20261222-b4-ntfs-delalloc-fixes-v14-0-bd44bfa84fa7@proton.me>
In-Reply-To: <20261222-b4-ntfs-delalloc-fixes-v14-0-bd44bfa84fa7@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: Christian Brauner <brauner@kernel.org>, Christoph Hellwig <hch@lst.de>, 
 "Darrick J. Wong" <djwong@kernel.org>, ntfs@lists.linux.dev, 
 linux-fsdevel@vger.kernel.org, linux-xfs@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Zhan Xusheng <zhanxusheng1024@gmail.com>, 
 stable@vger.kernel.org, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=2914;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=plft1SibLBfH0hufM7Ri75o6A4hflmdXyN6ADWvfPfI=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyt5X+Zpis9X9Fy6vQ3XdvA5Jt31WR+3N3ipDm5uqaLi
 2kmV/+hjlIWBjEuBlkxRZaO/zdCfEK+fVoWp9UHM4eVCWQIAxenAEzE2ouR4U+aQsrR7X9KP3qf
 3S720lXC9O+3p37mYYdX7OUWU4zNqWP4p6u87k+J4NTO2/YBeXYFFRG8cXtTth5rZ23V37c77sB
 JZgA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the runlist does not fit in one MFT record,
ntfs_mapping_pairs_build() returns -ENOSPC for every extent but
the last, without the number of delalloc clusters in them.
__ntfs_attr_update_mapping_pairs() then sets i_dealloc_clusters too low,
and st_blocks is too low until the clusters are written back. The next
patch also needs the right count, because it takes 0 to mean that
no delalloc cluster is left.

Return the count with -ENOSPC too, and start it again on a retry. Count
a run only once it is stored, because one that does not fit is stored
in the next extent.

Also count a delalloc run that the array starts in the middle of, and
those on volumes of NTFS 1.2 and older, which were left out.

Fixes: 11ccc9107dc4 ("ntfs: update runlist handling and cluster allocator")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/attrib.c  |  3 ++-
 fs/ntfs/runlist.c | 14 ++++++++------
 2 files changed, 10 insertions(+), 7 deletions(-)

diff --git a/fs/ntfs/attrib.c b/fs/ntfs/attrib.c
index 8686e1323b7..e7d45ef4033 100644
--- a/fs/ntfs/attrib.c
+++ b/fs/ntfs/attrib.c
@@ -3974,9 +3974,10 @@ static int __ntfs_attr_update_mapping_pairs(struct ntfs_inode *ni,
 	bool first_updated = false;
 	struct super_block *sb;
 	struct runlist_element *start_rl;
-	unsigned int de_cluster_count = 0;
+	unsigned int de_cluster_count;
 
 retry:
+	de_cluster_count = 0;
 	if (!ni || !ni->runlist.rl)
 		return -EINVAL;
 
diff --git a/fs/ntfs/runlist.c b/fs/ntfs/runlist.c
index b2fa1793821..b1e83c41f71 100644
--- a/fs/ntfs/runlist.c
+++ b/fs/ntfs/runlist.c
@@ -1523,6 +1523,8 @@ int ntfs_mapping_pairs_build(const struct ntfs_volume *vol, s8 *dst,
 		dst_next = dst + len_len + lcn_len + 1;
 		if (unlikely(dst_next > dst_max))
 			goto size_err;
+		if (rl->lcn == LCN_DELALLOC)
+			de_cnt += length - delta;
 		/* Update header byte. */
 		*dst = lcn_len << 4 | len_len;
 		/* Position at next mapping pairs array element. */
@@ -1566,24 +1568,24 @@ int ntfs_mapping_pairs_build(const struct ntfs_volume *vol, s8 *dst,
 			if (unlikely(lcn_len < 0))
 				goto size_err;
 			prev_lcn = ntfs_rl_disk_lcn(rl);
-		} else {
-			if (rl->lcn == LCN_DELALLOC)
-				de_cnt += rl->length;
+		} else
 			lcn_len = 0;
-		}
 		dst_next = dst + len_len + lcn_len + 1;
 		if (unlikely(dst_next > dst_max))
 			goto size_err;
+		if (rl->lcn == LCN_DELALLOC)
+			de_cnt += length;
 		/* Update header byte. */
 		*dst = lcn_len << 4 | len_len;
 		/* Position at next mapping pairs array element. */
 		dst = dst_next;
 	}
 	/* Success. */
-	if (de_cluster_count)
-		*de_cluster_count = de_cnt;
 	err = 0;
 size_err:
+	/* On -ENOSPC, count the runs that were stored. */
+	if (de_cluster_count)
+		*de_cluster_count = de_cnt;
 	/* Set stop vcn. */
 	if (stop_vcn)
 		*stop_vcn = rl->vcn;

-- 
2.56.1

