From: Bin Luo <luob87709@gmail.com>
To: Alasdair Kergon <agk@redhat.com>, Mike Snitzer <snitzer@kernel.org>, 
 Mikulas Patocka <mpatocka@redhat.com>, 
 Benjamin Marzinski <bmarzins@redhat.com>
Cc: dm-devel@lists.linux.dev, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org
Subject: [PATCH v3 1/2] dm-integrity: validate recalc_sector alignment in
 superblock
Date: Thu, 17 Dec 2026 16:26:57 +0800
Message-ID: <20261217082656.470-2-luob87709@gmail.com>
In-Reply-To: <20261217082656.470-1-luob87709@gmail.com>
References: <20261217082656.470-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797496016; l=4831;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=sZswPat7jlm25kuEK41vCB/KQ9WY8GiCyW7UVv+xdf0=;
 b=SWhs7IDVCqT2PzfaoqVTyqlJ5JDbCWmZ5OSp5up+rhMfedlMT0ahQUbKMmoO3VV5wPZBmePC7
 PUM3XJxRyi7DFpRYT4E1T2894/ux1nw7k+Y17E6t+Cpi8hsLi6r8zSI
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
modified while the device is suspended), or has SB_FLAG_RECALCULATING clear
with an unaligned inactive recalc_sector when opened with the "recalculate"
option (so dm_integrity_resume() merges saved SB_FLAG_RECALCULATING into
ic->sb->flags after reloading the on-disk superblock without zeroing
recalc_sector), dm_integrity_resume() triggers immediate kernel BUG()
crashes:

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

Fix this as follows:

- In dm_integrity_ctr(), reject an unaligned recalc_sector when
  SB_FLAG_RECALCULATING is set, unless recovery mode ('R') or
  reset_recalculate is requested (and after ic->recalculate_flag zeroes an
  inactive recalc_sector).
- In dm_integrity_resume(), zero ic->sb->recalc_sector when merging
  SB_FLAG_RECALCULATING from saved flags onto an on-disk superblock that
  lacked it (matching dm_integrity_ctr()), and validate alignment after the
  ic->mode == 'R' check whenever SB_FLAG_RECALCULATING is set and
  recalc_sector will not be reset by reset_recalculate, restoring
  ic->sb_copy and failing the device on mismatch.

Fixes: a3fcf7253139 ("dm integrity: recalculate checksums on creation")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
Changes in v3:
- Skip recalc_sector alignment rejection in recovery mode ('R') in both
  dm_integrity_ctr() and dm_integrity_resume() so damaged superblocks can
  still be opened read-only for data salvage.
- Zero ic->sb->recalc_sector in dm_integrity_resume() when merging saved
  SB_FLAG_RECALCULATING onto an on-disk superblock that lacked it, and
  skip rejection when reset_recalculate resets recalc_sector to 0.

Changes in v2:
- Guard against saved SB_FLAG_RECALCULATING flags in dm_integrity_resume().

 drivers/md/dm-integrity.c | 22 ++++++++++++++++++++++
 1 file changed, 22 insertions(+)

diff --git a/drivers/md/dm-integrity.c b/drivers/md/dm-integrity.c
index 6968e38..09e98e5 100644
--- a/drivers/md/dm-integrity.c
+++ b/drivers/md/dm-integrity.c
@@ -3945,12 +3945,26 @@ static void dm_integrity_resume(struct dm_target *ti)
 		goto skip_writes;
 
 	if ((ic->sb->flags & flags) != flags) {
+		if ((flags & cpu_to_le32(SB_FLAG_RECALCULATING)) &&
+		    !(ic->sb->flags & cpu_to_le32(SB_FLAG_RECALCULATING)))
+			ic->sb->recalc_sector = cpu_to_le64(0);
 		ic->sb->flags |= flags;
 		r = sync_rw_sb(ic, REQ_OP_WRITE | REQ_FUA);
 		if (unlikely(r))
 			dm_integrity_io_error(ic, "writing superblock", r);
 	}
 
+	if (unlikely((ic->sb->flags & cpu_to_le32(SB_FLAG_RECALCULATING)) &&
+		     (!ic->reset_recalculate_flag ||
+		      ((ic->sb->flags & cpu_to_le32(SB_FLAG_DIRTY_BITMAP)) &&
+		       ic->mode != 'B' && dm_integrity_disable_recalculate(ic))) &&
+		     (le64_to_cpu(ic->sb->recalc_sector) & (ic->sectors_per_block - 1)))) {
+		memcpy(ic->sb, ic->sb_copy, sizeof(struct superblock));
+		DMERR("Corrupted superblock, recalc_sector is not aligned to block_size");
+		dm_integrity_io_error(ic, "superblock check", -EINVAL);
+		goto skip_writes;
+	}
+
 	if (ic->provided_data_sectors != old_provided_data_sectors) {
 		if (ic->provided_data_sectors > old_provided_data_sectors &&
 		    ic->mode == 'B' &&
@@ -5395,6 +5409,14 @@ try_smaller_buffer:
 		ic->sb->recalc_sector = cpu_to_le64(0);
 	}
 
+	if (ic->mode != 'R' && !ic->reset_recalculate_flag &&
+	    (ic->sb->flags & cpu_to_le32(SB_FLAG_RECALCULATING)) &&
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


