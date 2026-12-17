From: Bin Luo <luob87709@gmail.com>
To: Alasdair Kergon <agk@redhat.com>, Mike Snitzer <snitzer@kernel.org>, 
 Mikulas Patocka <mpatocka@redhat.com>, 
 Benjamin Marzinski <bmarzins@redhat.com>
Cc: dm-devel@lists.linux.dev, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org
Subject: [PATCH 1/2] dm-integrity: validate recalc_sector alignment in
 superblock
Date: Thu, 17 Dec 2026 12:41:45 +0800
Message-ID: <20261217044144.492-2-luob87709@gmail.com>
In-Reply-To: <20261217044144.492-1-luob87709@gmail.com>
References: <20261217044144.492-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797482504; l=2895;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=cYjJcAZmyFZyZNhrLjcGuzz6+r/oxyuorX3KW5bPnv0=;
 b=vgU8GirjkAbkDOeddr28ZZpgtdwF6+qbOtfuKvDTit1yeEktAGmgK6GHm7JBArZmewWmEAvA1
 sQ+97pOfVnvDhAqX6tmlSvmFxw+akvB9cAnnz45xBOVpEncqsDEEV3v
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

When SB_FLAG_RECALCULATING is set in the on-disk superblock, dm-integrity
assumes sb->recalc_sector is aligned to ic->sectors_per_block.  With
block_size > 512 (ic->sectors_per_block > 1), neither dm_integrity_ctr()
nor dm_integrity_resume() checks this alignment.

If a crafted or corrupted superblock has SB_FLAG_RECALCULATING set with an
unaligned recalc_sector (either on initial load or after the superblock is
modified while the device is suspended), dm_integrity_resume() triggers
immediate kernel BUG() crashes:

- In journal, direct, or inline mode, integrity_recalc() and
  integrity_recalc_inline() pass the unaligned recalc_sector to
  add_new_range_and_wait() -> add_new_range():

    kernel BUG at drivers/md/dm-integrity.c:1226!
    RIP: 0010:add_new_range+0x2c0/0x490
    Call Trace:
     integrity_recalc+0x36c/0x1650

- In bitmap mode without SB_FLAG_DIRTY_BITMAP, dm_integrity_resume()
  passes the unaligned recalc_sector directly to block_bitmap_op():

    device-mapper: integrity: invalid bitmap access (1,7def,3,12,2)
    kernel BUG at drivers/md/dm-integrity.c:604!
    RIP: 0010:block_bitmap_op+0x501/0x610
    Call Trace:
     dm_integrity_resume+0x1804/0x2040

Reject an unaligned recalc_sector whenever SB_FLAG_RECALCULATING is set in
dm_integrity_ctr(), and validate it again in dm_integrity_resume() after
re-reading the superblock (restoring ic->sb_copy and failing the device on
mismatch).

Fixes: a3fcf7253139 ("dm integrity: recalculate checksums on creation")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
 drivers/md/dm-integrity.c | 15 +++++++++++++++
 1 file changed, 15 insertions(+)

diff --git a/drivers/md/dm-integrity.c b/drivers/md/dm-integrity.c
index 6968e38..9924d42 100644
--- a/drivers/md/dm-integrity.c
+++ b/drivers/md/dm-integrity.c
@@ -3941,6 +3941,14 @@ static void dm_integrity_resume(struct dm_target *ti)
 		goto skip_writes;
 	}
 
+	if (unlikely((ic->sb->flags & cpu_to_le32(SB_FLAG_RECALCULATING)) &&
+		     (le64_to_cpu(ic->sb->recalc_sector) & (ic->sectors_per_block - 1)))) {
+		memcpy(ic->sb, ic->sb_copy, sizeof(struct superblock));
+		DMERR("Corrupted superblock, recalc_sector is not aligned to block_size");
+		dm_integrity_io_error(ic, "superblock check", -EINVAL);
+		goto skip_writes;
+	}
+
 	if (ic->mode == 'R')
 		goto skip_writes;
 
@@ -5395,6 +5403,13 @@ try_smaller_buffer:
 		ic->sb->recalc_sector = cpu_to_le64(0);
 	}
 
+	if (ic->sb->flags & cpu_to_le32(SB_FLAG_RECALCULATING) &&
+	    (le64_to_cpu(ic->sb->recalc_sector) & (ic->sectors_per_block - 1))) {
+		ti->error = "Corrupted superblock, recalc_sector is not aligned to block_size";
+		r = -EINVAL;
+		goto bad;
+	}
+
 	if (ic->internal_hash) {
 		ic->recalc_wq = alloc_workqueue("dm-integrity-recalc",
 						WQ_MEM_RECLAIM | WQ_PERCPU, 1);
-- 
2.43.0


