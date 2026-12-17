From: Bin Luo <luob87709@gmail.com>
To: Alasdair Kergon <agk@redhat.com>, Mike Snitzer <snitzer@kernel.org>, 
 Mikulas Patocka <mpatocka@redhat.com>, 
 Benjamin Marzinski <bmarzins@redhat.com>
Cc: dm-devel@lists.linux.dev, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org
Subject: [PATCH v2 1/2] dm-integrity: validate recalc_sector alignment in
 superblock
Date: Thu, 17 Dec 2026 13:14:40 +0800
Message-ID: <20261217051439.478-2-luob87709@gmail.com>
In-Reply-To: <20261217051439.478-1-luob87709@gmail.com>
References: <20261217051439.478-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797484479; l=3906;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=Y71G04iEN1uubtzs5I/RJM5eP0ehmyGiqzPRr56onRY=;
 b=Q61ZI/JZkpAlgKiZ6B5te7MY8WVS8Fa0l5XnQx59iqPTbDZb1OehIvBmSUJ6UEvzz5F8bmhUa
 blhNNwxGm20DGme1SSjsTJozq1ulUg/kZsZr5AvpPfHp0OEVzHsrSx1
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
with an unaligned recalc_sector when opened with the "recalculate" option
(so dm_integrity_resume() merges saved SB_FLAG_RECALCULATING back into
ic->sb->flags after reloading the on-disk superblock),
dm_integrity_resume() triggers immediate kernel BUG() crashes:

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

Reject an unaligned recalc_sector in dm_integrity_ctr() whenever
SB_FLAG_RECALCULATING is set or ic->recalculate_flag is enabled (before
recalculate_flag clears recalc_sector in memory), and validate it again in
dm_integrity_resume() against (ic->sb->flags | flags) after re-reading the
superblock (restoring ic->sb_copy and failing the device on mismatch before
persisting saved flags).

Fixes: a3fcf7253139 ("dm integrity: recalculate checksums on creation")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
Changes in v2:
- Check (ic->sb->flags | flags) in dm_integrity_resume() so saved
  SB_FLAG_RECALCULATING cannot bypass the alignment check when the on-disk
  superblock has SB_FLAG_RECALCULATING clear with an unaligned recalc_sector.
- Check recalc_sector alignment in dm_integrity_ctr() before
  ic->recalculate_flag zeroes it in memory, covering both on-disk
  SB_FLAG_RECALCULATING and the "recalculate" constructor option.

 drivers/md/dm-integrity.c | 15 +++++++++++++++
 1 file changed, 15 insertions(+)

diff --git a/drivers/md/dm-integrity.c b/drivers/md/dm-integrity.c
index 6968e38..c6f2d42 100644
--- a/drivers/md/dm-integrity.c
+++ b/drivers/md/dm-integrity.c
@@ -3941,6 +3941,14 @@ static void dm_integrity_resume(struct dm_target *ti)
 		goto skip_writes;
 	}
 
+	if (unlikely(((ic->sb->flags | flags) & cpu_to_le32(SB_FLAG_RECALCULATING)) &&
+		     (le64_to_cpu(ic->sb->recalc_sector) & (ic->sectors_per_block - 1)))) {
+		memcpy(ic->sb, ic->sb_copy, sizeof(struct superblock));
+		DMERR("Corrupted superblock, recalc_sector is not aligned to block_size");
+		dm_integrity_io_error(ic, "superblock check", -EINVAL);
+		goto skip_writes;
+	}
+
 	if (ic->mode == 'R')
 		goto skip_writes;
 
@@ -5390,6 +5398,13 @@ try_smaller_buffer:
 	DEBUG_print("	log2_buffer_sectors %u\n", ic->log2_buffer_sectors);
 	DEBUG_print("	bits_in_journal %llu\n", bits_in_journal);
 
+	if (((ic->sb->flags & cpu_to_le32(SB_FLAG_RECALCULATING)) || ic->recalculate_flag) &&
+	    (le64_to_cpu(ic->sb->recalc_sector) & (ic->sectors_per_block - 1))) {
+		ti->error = "Corrupted superblock, recalc_sector is not aligned to block_size";
+		r = -EINVAL;
+		goto bad;
+	}
+
 	if (ic->recalculate_flag && !(ic->sb->flags & cpu_to_le32(SB_FLAG_RECALCULATING))) {
 		ic->sb->flags |= cpu_to_le32(SB_FLAG_RECALCULATING);
 		ic->sb->recalc_sector = cpu_to_le64(0);
-- 
2.43.0


