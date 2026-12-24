From: Daejun Park <daejun7.park@samsung.com>
Date: Thu, 24 Dec 2026 19:48:37 +0900
Subject: [PATCH 3/3] f2fs: keep PREFLUSH and FUA when merging node writes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-f2fs-flush-devices-v1-3-f3429df74774@samsung.com>
References: <20261224-f2fs-flush-devices-v1-0-f3429df74774@samsung.com>
In-Reply-To: <20261224-f2fs-flush-devices-v1-0-f3429df74774@samsung.com>
To: Jaegeuk Kim <jaegeuk@kernel.org>, Chao Yu <chao@kernel.org>
Cc: Jingbo Fan <fanjingbo1@gmail.com>, Daeho Jeong <daeho43@gmail.com>, 
 linux-f2fs-devel@lists.sourceforge.net, linux-kernel@vger.kernel.org, 
 pdaejun@gmail.com, stable@vger.kernel.org, 
 Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798109314; l=1789;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=GCinYUNRKVQJff1z0YFeHZha/fmOyqLXA5j0IFu1EO0=;
 b=2XvP6MhrjCzvw/dM3ciQS6Kgp5iXVa6D3PjcMYWPuhFPmiVtpUmc4ATuiyXkmm6Fj/SqDEi0W
 DcsoeaqswgrACBiztaI7ORwKp0Eq7CtElTvbxkIF5ux3oYd3XuxpGmg
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The last node block of an atomic commit carries REQ_PREFLUSH | REQ_FUA.
io_type_is_mergeable() ignores both flags, so the block can join a bio
that was opened without them, and they are lost.

A power cut can then drop a commit that returned seconds ago, or keep its
node blocks without the data. fsync() with fsync_mode=strict can lose its
flush the same way.

Set the flags on the bio when such a block joins it. On several devices
this needs "f2fs: flush all devices before an atomic commit" and "f2fs:
flush all devices before a strict fsync of new blocks".

Fixes: 44749759d5e6 ("f2fs: merge FUA command with the existing writes")
Cc: stable@vger.kernel.org
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
Of 100 atomic commits that write 4 node blocks each, 100 sent no PREFLUSH
or FUA before, and 0 after.

In a QEMU guest on an NVMe SSD, back to back commits of this kind took
58 us each before, because they did not flush, and 1.4 ms after. With one
node block they take 1.4 ms in both. With 20 ms between commits, both take
about 0.1 ms before and after.

f2fs_submit_cache_write() is new in v7.4-rc1. v6.18 to v7.3 need the same
lines in f2fs_submit_page_write().
---
 fs/f2fs/data.c | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/fs/f2fs/data.c b/fs/f2fs/data.c
index c952c526aa..0e76f20150 100644
--- a/fs/f2fs/data.c
+++ b/fs/f2fs/data.c
@@ -1530,6 +1530,9 @@ void f2fs_submit_cache_write(struct f2fs_io_info *fio)
 	f2fs_bio_add_cache(fio, io->bio);
 	F2FS_BIO(io->bio)->entry_cnt++;
 
+	/* io_type_is_mergeable() lets a flush/FUA block join a plain bio */
+	io->bio->bi_opf |= fio->op_flags & (REQ_PREFLUSH | REQ_FUA);
+
 	io->last_block_in_bio = fio->new_blkaddr;
 
 #ifdef CONFIG_BLK_DEV_ZONED

-- 
2.43.0

