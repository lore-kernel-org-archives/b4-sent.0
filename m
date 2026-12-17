From: Bin Luo <luob87709@gmail.com>
To: Alasdair Kergon <agk@redhat.com>, Mike Snitzer <snitzer@kernel.org>, 
 Mikulas Patocka <mpatocka@redhat.com>, 
 Benjamin Marzinski <bmarzins@redhat.com>
Cc: dm-devel@lists.linux.dev, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org
Subject: [PATCH v2 2/2] dm-integrity: reject dirty bitmap and skip journal
 replay in inline mode
Date: Thu, 17 Dec 2026 13:14:41 +0800
Message-ID: <20261217051439.478-3-luob87709@gmail.com>
In-Reply-To: <20261217051439.478-1-luob87709@gmail.com>
References: <20261217051439.478-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797484479; l=3282;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=hgbwdW/9SDMQmOycshYGJKud0satMt+kKg/JFFbQyCs=;
 b=sITUzsyREFi3UCl3NMTtgQmekS3HQk2QYwJeBNMmrtB+z8nGAo0FEdWrNz8LLppb7nM1Py3lh
 +5hHV1MEpdaBjuaAs4x0UxuoRQEUC3DiezqhcfjNvXB5qeSUs3sEJM2
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

In inline mode ('I'), dm_integrity_ctr() skips create_journal() and leaves
ic->journal as NULL with ic->journal_sections == 0, while
ic->n_bitmap_blocks is still non-zero and ic->journal_section_sectors is
JOURNAL_BLOCK_SECTORS.

However, neither dm_integrity_ctr() nor superblock_changed() rejects
SB_FLAG_DIRTY_BITMAP in inline mode.  If a superblock has
SB_FLAG_DIRTY_BITMAP set (either at constructor time or modified while the
device is suspended), dm_integrity_resume() calls rw_journal_sectors() to
read the bitmap into ic->journal (NULL), causing an immediate NULL pointer
dereference:

  KASAN: null-ptr-deref in range [0x0000000000000008-0x000000000000000f]
  RIP: 0010:list_get_page+0x74/0x1a0
  Call Trace:
   rw_journal_sectors+0x249/0x580
   dm_integrity_resume+0x60a/0x2040

In addition, when SB_FLAG_DIRTY_BITMAP is clear, dm_integrity_resume()
calls replay_journal(), which only skips recovery mode ('R') and not
inline mode ('I').  If dm_integrity_failed(ic) is set (e.g. after a
superblock read error), replay_journal() jumps to clear_journal and calls
init_journal(ic, s, 1, erase_seq), which accesses ic->journal[0] (NULL).

Reject SB_FLAG_DIRTY_BITMAP in dm_integrity_ctr() for inline mode, treat
SB_FLAG_DIRTY_BITMAP as immutable in superblock_changed() for inline mode,
and return early from replay_journal() when ic->mode == 'I'.

Fixes: fb0987682c62 ("dm-integrity: introduce the Inline mode")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
 drivers/md/dm-integrity.c | 18 +++++++++++++-----
 1 file changed, 13 insertions(+), 5 deletions(-)

diff --git a/drivers/md/dm-integrity.c b/drivers/md/dm-integrity.c
index c6f2d42..23cef53 100644
--- a/drivers/md/dm-integrity.c
+++ b/drivers/md/dm-integrity.c
@@ -3636,7 +3636,7 @@ static void replay_journal(struct dm_integrity_c *ic)
 	bool journal_empty;
 	unsigned char unused, last_used, want_commit_seq;
 
-	if (ic->mode == 'R')
+	if (ic->mode == 'R' || ic->mode == 'I')
 		return;
 
 	if (ic->journal_uptodate)
@@ -3879,10 +3879,13 @@ static void dm_integrity_postsuspend(struct dm_target *ti)
  */
 static bool superblock_changed(struct dm_integrity_c *ic)
 {
-	const __le32 immutable_flags = cpu_to_le32(SB_FLAG_HAVE_JOURNAL_MAC |
-						   SB_FLAG_FIXED_PADDING |
-						   SB_FLAG_FIXED_HMAC |
-						   SB_FLAG_INLINE);
+	__le32 immutable_flags = cpu_to_le32(SB_FLAG_HAVE_JOURNAL_MAC |
+					     SB_FLAG_FIXED_PADDING |
+					     SB_FLAG_FIXED_HMAC |
+					     SB_FLAG_INLINE);
+
+	if (ic->mode == 'I')
+		immutable_flags |= cpu_to_le32(SB_FLAG_DIRTY_BITMAP);
 
 	return memcmp(ic->sb->magic, ic->sb_copy->magic, sizeof(ic->sb->magic)) != 0 ||
 	       ic->sb->log2_interleave_sectors != ic->sb_copy->log2_interleave_sectors ||
@@ -5285,6 +5288,11 @@ static int dm_integrity_ctr(struct dm_target *ti, unsigned int argc, char **argv
 			ti->error = "Corrupted superblock, journal_sections is not 0";
 			goto bad;
 		}
+		if (ic->sb->flags & cpu_to_le32(SB_FLAG_DIRTY_BITMAP)) {
+			r = -EINVAL;
+			ti->error = "Corrupted superblock, dirty bitmap not allowed in inline mode";
+			goto bad;
+		}
 	}
 	/* make sure that ti->max_io_len doesn't overflow */
 	if (!ic->meta_dev) {
-- 
2.43.0


