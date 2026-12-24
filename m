From: Daejun Park <daejun7.park@samsung.com>
Date: Thu, 24 Dec 2026 20:58:50 +0900
Subject: [PATCH 2/3] ext4: keep valid groups usable next to a faulty bitmap
 in the cache
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-mb-faulty-bitmap-v1-2-ef15dd836a4d@samsung.com>
References: <20261224-mb-faulty-bitmap-v1-0-ef15dd836a4d@samsung.com>
In-Reply-To: <20261224-mb-faulty-bitmap-v1-0-ef15dd836a4d@samsung.com>
To: Theodore Ts'o <tytso@mit.edu>, 
 Andreas Dilger <adilger.kernel@dilger.ca>
Cc: Baokun Li <libaokun@linux.alibaba.com>, Jan Kara <jack@suse.cz>, 
 Ojaswin Mujoo <ojaswin@linux.ibm.com>, 
 "Ritesh Harjani (IBM)" <ritesh.list@gmail.com>, 
 Zhang Yi <yi.zhang@huawei.com>, Lukas Czerner <lukas@czerner.cz>, 
 linux-ext4@vger.kernel.org, linux-kernel@vger.kernel.org, pdaejun@gmail.com, 
 stable@vger.kernel.org, Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798113528; l=1864;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=9otnhLDWh9Y4nTemBMmsPFBZ+R50kh6xz4Y1eDCkb2k=;
 b=e8R2gad5S0IauKJBCzfUEMlDjXAFQ1ZV/i8az7dbNfcA3ilUgWI1AExUc29EgAn2OAUfTKy7s
 7Uc97g/+FKdCBgScfv/53pjKCaV2huQrhL06txSRvladGEBUtsAWjNc
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A buddy cache folio can hold several groups, for example two with 1KiB
blocks and 4KiB pages. If a faulty bitmap is already in the buffer
cache, ext4_mb_init_cache() initializes none of them.

The valid groups still count as free space but cannot be used. When the
filesystem fills up, delayed allocation then loses data.

Skip only the faulty group, as for a bitmap that fails while it is read.

Do not apply this without the previous patch. A faulty group that was
initialized before can now load with all blocks used, and
FS_IOC_GETFSMAP then reports it as fully used. If it is alone in its
folio, the first loads still fail.

Fixes: bbdc322f2c60 ("ext4: try to initialize all groups we can in case of failure on ppc64")
Cc: stable@vger.kernel.org # only together with the previous patch
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
With 1KiB blocks and one corrupted bitmap that the prefetch had already
read, filling the filesystem lost data in 3 of 3 runs without the series
and in 0 of 3 with it.
---
 fs/ext4/mballoc.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/fs/ext4/mballoc.c b/fs/ext4/mballoc.c
index b78bf33f95..15f15a77cb 100644
--- a/fs/ext4/mballoc.c
+++ b/fs/ext4/mballoc.c
@@ -1437,7 +1437,7 @@ static int ext4_mb_init_cache(struct folio *folio, char *incore, gfp_t gfp)
 		if (IS_ERR(bh[i])) {
 			err = PTR_ERR(bh[i]);
 			bh[i] = NULL;
-			goto out;
+			continue;
 		}
 		mb_debug(sb, "read bitmap for group %u\n", group);
 	}
@@ -1460,7 +1460,7 @@ static int ext4_mb_init_cache(struct folio *folio, char *incore, gfp_t gfp)
 			break;
 
 		if (!bh[group - first_group])
-			/* skip initialized uptodate buddy */
+			/* skip initialized uptodate buddy or faulty bitmap */
 			continue;
 
 		if (!buffer_verified(bh[group - first_group]))

-- 
2.43.0

