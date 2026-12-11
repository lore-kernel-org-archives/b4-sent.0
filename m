From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Fri, 11 Dec 2026 23:31:22 +0100
Subject: [PATCH v3 4/6] ntfs: do not consume delalloc reservations for
 compressed writes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-b4-ntfs-compress-fix-v3-4-bb0a356aa6e2@proton.me>
References: <20261211-b4-ntfs-compress-fix-v3-0-bb0a356aa6e2@proton.me>
In-Reply-To: <20261211-b4-ntfs-compress-fix-v3-0-bb0a356aa6e2@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, stable@vger.kernel.org, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=2077;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=BGy8DeuwKlZZwMqTVS9NorkpibLFSP5mLOiS7LKiG4w=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyZyu1xckdevPy8aa+t8NzGam63JVPNuVXjp0XbJbJ9C
 zlwiDO6o5SFQYyLQVZMkaXj/40Qn5Bvn5bFafXBzGFlAhnCwMUpABNZYMzIcOjb3MCQbZe7L7Qe
 zNnFu6pa5/COgi0793Bmf+h8/6fp1HqG/w47E7TX7io38OpfUMuXt04qlLEr94av4Zqi8EDN5L5
 AdgA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ntfs_cb_cluster_alloc() passes true for is_dealloc
to ntfs_cluster_alloc() as if the compressed write were writeback
converting a delalloc run. Writes to a compressed file never reserve
delayed allocation. They go to disk right away in ntfs_write_cb().
So the allocation skips the check of the free clusters against
vol->dirty_clusters, may take clusters that are promised to the dirty
data of other files, and then subtracts what it allocated from
vol->dirty_clusters, dropping those files' reservations. Writeback
of their data later fails with -ENOSPC and the data is lost.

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
---
 fs/ntfs/compress.c | 6 +++++-
 1 file changed, 5 insertions(+), 1 deletion(-)

diff --git a/fs/ntfs/compress.c b/fs/ntfs/compress.c
index eef9a21ac80..1ddfcc395a4 100644
--- a/fs/ntfs/compress.c
+++ b/fs/ntfs/compress.c
@@ -1365,9 +1365,13 @@ static struct runlist_element *ntfs_cb_cluster_alloc(struct ntfs_volume *vol,
 	if (!rlc)
 		return ERR_PTR(-ENOMEM);
 
+	/*
+	 * Compressed data is written right away and never reserved delayed
+	 * allocation: the clusters reserved for other files are not free.
+	 */
 	while (got < count) {
 		rl = ntfs_cluster_alloc(vol, vcn + got, count - got, -1,
-					DATA_ZONE, false, true, true);
+					DATA_ZONE, false, true, false);
 		if (IS_ERR(rl)) {
 			if (n && ntfs_cluster_free_from_rl(vol, rlc))
 				ntfs_error(vol->sb, "Failed to free hot clusters.");

-- 
2.56.1

