From: Daejun Park <daejun7.park@samsung.com>
Date: Wed, 23 Dec 2026 20:31:28 +0900
Subject: [PATCH] f2fs: cache: rotate busy entries in the shrinker
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-f2fs-shrink-rotate-v1-1-10d349fe96d3@samsung.com>
X-B4-Tracking: v=1; b=H4sIAA+xK2sC/x3MzQpAUBBA4VfRrE0x/uJVZHExl0ldmpGUvLub5
 bc45wFjFTbokgeULzHZQ0SeJjCtLiyMMkcDZVTnRAV68oa2qoQNdT/dyUjt6OaqyerSVxDDQ9n
 L/U/74X0/8Vnt7WQAAAA=
To: Jaegeuk Kim <jaegeuk@kernel.org>, Chao Yu <chao@kernel.org>
Cc: Wenjie Qi <qiwenjie@xiaomi.com>, linux-f2fs-devel@lists.sourceforge.net, 
 linux-kernel@vger.kernel.org, pdaejun@gmail.com, stable@vger.kernel.org, 
 Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798025487; l=2159;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=9/ntBytpT7DhMV8tLqEWxWBMg3LCsjXT7GeJcJg0sq0=;
 b=pZ28JCKd7tQZXRNQJX88kEFylan958PSwciLhA37V6sAUaBP8tjKmISo/4xBxqhnDoo9/3rth
 dptE+Jih4wYBAJHLrLOeT6LmGuhX3rCLq+p/0Scuxn/9OxgsdH5ZRQ7
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

f2fs_do_shrink_cache() leaves dirty, writeback, locked and in-use entries
at the head of the LRU list, but counts them as scanned. A call usually
scans 128 entries. Once 128 busy entries are at the head, every call
looks at the same ones and frees nothing.

Inode blocks of regular files are normally written only by fsync or a
checkpoint. In a guest with 1.5 GiB of memory and no swap, 1000 new files
were enough. Repeated reads of a file with 280,000 direct node blocks
then grew the node cache to 1.1 GiB. A program that needed 700 MiB was
OOM-killed.

Move busy entries to the tail, as is already done for referenced entries.
The same program then completes.

Fixes: fe1c66b4a6e1 ("f2fs: cache: introduce shrinker")
Cc: stable@vger.kernel.org
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
35 seconds of reads, then the 700 MiB program, on v7.4-rc1 with the f2fs
files of the dev branch:

  1000 new files, sequential reads: OOM in 3 of 3 runs, 0 of 4 patched
   200 new files, random reads:     OOM in 3 of 3 runs, 0 of 3 patched

A checkpoint 59 to 81 seconds after the start ended the state in two
longer runs without the patch.
---
 fs/f2fs/cache.c | 9 +++++----
 1 file changed, 5 insertions(+), 4 deletions(-)

diff --git a/fs/f2fs/cache.c b/fs/f2fs/cache.c
index 5804691e3..6c0b52736 100644
--- a/fs/f2fs/cache.c
+++ b/fs/f2fs/cache.c
@@ -623,13 +623,14 @@ static unsigned long f2fs_do_shrink_cache(struct f2fs_cached_block_list *cache,
 			continue;
 		}
 
+		/* Rotate busy entries too, to reach clean ones behind them */
 		if (f2fs_cache_test_dirty(entry) ||
 		    f2fs_cache_test_writeback(entry) ||
-		    f2fs_cache_test_locked(entry))
-			continue;
-
-		if (f2fs_cache_refcount(entry) != 1)
+		    f2fs_cache_test_locked(entry) ||
+		    f2fs_cache_refcount(entry) != 1) {
+			list_move_tail(&entry->list, &cache->lru_list);
 			continue;
+		}
 
 		list_move_tail(&entry->list, &dispose_list);
 	}

---
base-commit: 7b9e3243d8c3b553e14c283d111f274308f8975a
change-id: 20261223-f2fs-shrink-rotate-29bad57064f5

Best regards,
-- 
Daejun Park <daejun7.park@samsung.com>

