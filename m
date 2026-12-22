From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Tue, 22 Dec 2026 13:59:18 +0100
Subject: [PATCH v7 01/14] ntfs: do not consume delalloc reservations for
 compressed writes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-b4-ntfs-compress-fix-v7-1-f530d07951cd@proton.me>
References: <20261222-b4-ntfs-compress-fix-v7-0-f530d07951cd@proton.me>
In-Reply-To: <20261222-b4-ntfs-compress-fix-v7-0-f530d07951cd@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, stable@vger.kernel.org, 
 Ernest Borowski <ernest.borowski.git@proton.me>, 
 Baolin Liu <liubaolin@kylinos.cn>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=2049;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=0CgGKy1isyCMiG3O6Va+nf7gAhQ7BvOTBIrwxVAnjo4=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmytErW+aXMOF9yOf9MfaZjWmrswetauVPvjvradKu+u7
 LnZeaSjo5SFQYyLQVZMkaXj/40Qn5Bvn5bFafXBzGFlAhnCwMUpABOpWcXwT/2Z5kMehvOvGY0l
 ox7/OVbno1+x5cLtCO+rO8sv5J4W0WL4n3+P54ZmIl/QPrb6x190mPQubTBcE2wSIcF8hvm/okg
 5EwA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ntfs_write_cb() passes true for is_dealloc to ntfs_cluster_alloc()
as if the compressed write were writeback converting a delalloc run.
Writes to a compressed file never reserve delayed allocation. They
go to disk right away in ntfs_write_cb(). So the allocation skips
the check of the free clusters against vol->dirty_clusters, may take
clusters that are promised to the dirty data of other files, and then
subtracts what it allocated from vol->dirty_clusters, dropping those
files' reservations. Writeback of their data later fails with -ENOSPC
and the data is lost.

Reproducer: on a 64 MiB volume, a buffered write without sync takes all
but 16 free clusters. Then 512 KiB of incompressible data is written
into a compressed file. The write succeeds, and after sync and a remount
448 KiB of the buffered data is lost with 4 KiB clusters (504 KiB with
512-byte clusters).

Pass false for is_dealloc, as other allocations without a reservation
do. The compressed write now fails with -ENOSPC when too few free
clusters are left outside the reservations.

Fixes: 495e90fa3348 ("ntfs: update attrib operations")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
Reviewed-by: Baolin Liu <liubaolin@kylinos.cn>
---
 fs/ntfs/compress.c | 6 +++++-
 1 file changed, 5 insertions(+), 1 deletion(-)

diff --git a/fs/ntfs/compress.c b/fs/ntfs/compress.c
index 688d13239a8..0decbf93517 100644
--- a/fs/ntfs/compress.c
+++ b/fs/ntfs/compress.c
@@ -1431,8 +1431,12 @@ static int ntfs_write_cb(struct ntfs_inode *ni, loff_t pos, struct page **pages,
 
 	new_length = ntfs_bytes_to_cluster(vol, round_up(bio_size, vol->cluster_size));
 
+	/*
+	 * Compressed data is written right away and never reserved delayed
+	 * allocation: the clusters reserved for other files are not free.
+	 */
 	rlc = ntfs_cluster_alloc(vol, new_vcn, new_length, -1, DATA_ZONE,
-			false, true, true);
+			false, true, false);
 	if (IS_ERR(rlc)) {
 		err = PTR_ERR(rlc);
 		goto out;

-- 
2.56.1

