From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Mon, 21 Dec 2026 09:20:45 +0100
Subject: [PATCH v12 19/21] ntfs: count the delalloc clusters of every
 attribute extent
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-b4-ntfs-delalloc-fixes-v12-19-a08e6c1855ee@proton.me>
References: <20261221-b4-ntfs-delalloc-fixes-v12-0-a08e6c1855ee@proton.me>
In-Reply-To: <20261221-b4-ntfs-delalloc-fixes-v12-0-a08e6c1855ee@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: Christian Brauner <brauner@kernel.org>, Christoph Hellwig <hch@lst.de>, 
 "Darrick J. Wong" <djwong@kernel.org>, ntfs@lists.linux.dev, 
 linux-fsdevel@vger.kernel.org, linux-xfs@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Zhan Xusheng <zhanxusheng1024@gmail.com>, 
 stable@vger.kernel.org, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=2384;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=zT9aB1qTsow9i3IJsNzNOCDZsZ3a46xHf9uMyW1geqU=;
 b=kA0DAAoWcwdpo3piFP8ByyZiAGso4U2gocTFOyOue69p4XZLf5K3SiaMggcEAsL8b6hlVx2PS
 Ih1BAAWCgAdFiEEiP/YVExU9vKmXiqOcwdpo3piFP8FAmso4U0ACgkQcwdpo3piFP8d7AD/fT97
 bU2JuuX1YtL7zoRRDA/68pSjIMdm8pzULsJ+y9sBAN/7GOE66GpmdOk/j6J1K0MnsjxlY0qEtsQ
 pdfRsT7UJ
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

Fixes: 11ccc9107dc4 ("ntfs: update runlist handling and cluster allocator")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/attrib.c  |  3 ++-
 fs/ntfs/runlist.c | 12 ++++++------
 2 files changed, 8 insertions(+), 7 deletions(-)

diff --git a/fs/ntfs/attrib.c b/fs/ntfs/attrib.c
index 10066880300..b8be89c43c8 100644
--- a/fs/ntfs/attrib.c
+++ b/fs/ntfs/attrib.c
@@ -3973,9 +3973,10 @@ static int __ntfs_attr_update_mapping_pairs(struct ntfs_inode *ni,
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
index c94a3696e82..9b998e7dca0 100644
--- a/fs/ntfs/runlist.c
+++ b/fs/ntfs/runlist.c
@@ -1555,24 +1555,24 @@ int ntfs_mapping_pairs_build(const struct ntfs_volume *vol, s8 *dst,
 			if (unlikely(lcn_len < 0))
 				goto size_err;
 			prev_lcn = rl->lcn;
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

