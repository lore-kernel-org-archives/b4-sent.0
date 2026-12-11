From: Dickson Wu <dickson.wu@certik.com>
Date: Fri, 11 Dec 2026 10:28:13 +0000
Subject: [PATCH 6.1.y v2] btrfs: ensure no dirty metadata is written back
 for an fs with errors
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-btrfs-meta-61-v2-v2-1-166de6924ea5@certik.com>
X-B4-Tracking: v=1; b=H4sIADzQG2sC/12NwQ7CIBBEf6XZs1sFdU38FeMB6GIxCobFRtP03
 wW9eZyXmTczCOfAAsduhsxTkJBiDXrVgRtNvDCGoWbQG01KK4W2ZC9452KQFE4avWHe0Z63ByK
 os0dmH15f5QmoV/0bzj8sT3tlV5quFa0RRptNdGNDwnEoKd2w8fX/DSzLB/RpqOSsAAAA
X-Change-ID: 20261211-btrfs-meta-61-v2-faee465e3766
To: stable@vger.kernel.org
Cc: Qu Wenruo <wqu@suse.com>, David Sterba <dsterba@suse.com>, 
 linux-btrfs@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796984892; l=3928;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=a/0vVoAPdC9dVDzpJxghr9pY2gmbNahdHiTrOY19Vxo=;
 b=hM+UNmQDQhdYcvBjI5tEsLFjvSKI7GLOapSUPnsxQa7kMdeU5xMzKT8E9GTKJZEfiKDUx/5qi
 YvWTPbzWJZ2D5RLm0IxzfZYuwHTlj7kEuldK5LijGW+Da7x4XL4A7K7
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Qu Wenruo <wqu@suse.com>

commit 2618849f31e7cf51fadd4a5242458501a6d5b315 upstream.

[BUG]
During development of a minor feature (make sure all btrfs_bio::end_io()
is called in task context), I noticed a crash in generic/388, where
metadata writes triggered new works after btrfs_stop_all_workers().

It turns out that it can even happen without any code modification, just
using RAID5 for metadata and the same workload from generic/388 is going
to trigger the use-after-free.

[CAUSE]
If btrfs hits an error, the fs is marked as error, no new
transaction is allowed thus metadata is in a frozen state.

But there are some metadata modifications before that error, and they are
still in the btree inode page cache.

Since there will be no real transaction commit, all those dirty folios
are just kept as is in the page cache, and they can not be invalidated
by invalidate_inode_pages2() call inside close_ctree(), because they are
dirty.

And finally after btrfs_stop_all_workers(), we call iput() on btree
inode, which triggers writeback of those dirty metadata.

And if the fs is using RAID56 metadata, this will trigger RMW and queue
new works into rmw_workers, which is already stopped, causing warning
from queue_work() and use-after-free.

[FIX]
Add a special handling for write_one_eb(), that if the fs is already in
an error state, immediately mark the bbio as failure, instead of really
submitting them.

Then during close_ctree(), iput() will just discard all those dirty
tree blocks without really writing them back, thus no more new jobs for
already stopped-and-freed workqueues.

The extra discard in write_one_eb() also acts as an extra safenet.
E.g. the transaction abort is triggered by some extent/free space
tree corruptions, and since extent/free space tree is already corrupted
some tree blocks may be allocated where they shouldn't be (overwriting
existing tree blocks). In that case writing them back will further
corrupting the fs.

CC: stable@vger.kernel.org # 6.6+
Reviewed-by: Filipe Manana <fdmanana@suse.com>
Signed-off-by: Qu Wenruo <wqu@suse.com>
Signed-off-by: David Sterba <dsterba@suse.com>
[ adapted to 6.1.y: guard the shared metadata bio submission path ]
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
Changes in v2:
- Sent on its own; v1 was wrongly bundled with an unrelated ALSA fix.

6.1.y has no write_one_eb() bio submission and its BTRFS_FS_ERROR()
is a boolean, so the check sits in btrfs_submit_metadata_bio(), after
the read branch and before checksumming, and ends the bio with
-EROFS. Every metadata writeback bio in 6.1.y goes through it.

Tested on v6.1.194: x86_64 W=1 builds of disk-io.o and extent_io.o,
base vs patched, no new warnings; base and patched kernels pass the
built-in btrfs sanity tests under QEMU/KVM. The error-state writeback
path was checked in the source, not exercised.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.
---
 fs/btrfs/disk-io.c | 9 +++++++++
 1 file changed, 9 insertions(+)

diff --git a/fs/btrfs/disk-io.c b/fs/btrfs/disk-io.c
index e7b7e852b7aa..bdc76c8c047d 100644
--- a/fs/btrfs/disk-io.c
+++ b/fs/btrfs/disk-io.c
@@ -760,6 +760,15 @@ void btrfs_submit_metadata_bio(struct inode *inode, struct bio *bio, int mirror_
 		return;
 	}
 
+	/*
+	 * If the fs is already in error status, do not submit any writeback
+	 * but immediately finish it.
+	 */
+	if (unlikely(BTRFS_FS_ERROR(fs_info))) {
+		btrfs_bio_end_io(bbio, errno_to_blk_status(-EROFS));
+		return;
+	}
+
 	/*
 	 * Kthread helpers are used to submit writes so that checksumming can
 	 * happen in parallel across all CPUs.

---
base-commit: 4560fa720c48d7341a248bbd0d722db71ba6b421
change-id: 20261211-btrfs-meta-61-v2-faee465e3766

Best regards,
--  
Dickson Wu <dickson.wu@certik.com>

