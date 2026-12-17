From: Bin Luo <luob87709@gmail.com>
To: Alasdair Kergon <agk@redhat.com>, Mike Snitzer <snitzer@kernel.org>, 
 Mikulas Patocka <mpatocka@redhat.com>, 
 Benjamin Marzinski <bmarzins@redhat.com>
Cc: dm-devel@lists.linux.dev, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org
Subject: [PATCH v3 0/2] dm-integrity: fix superblock validation crashes on
 ctr and resume
Date: Thu, 17 Dec 2026 16:26:56 +0800
Message-ID: <20261217082656.470-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797496016; l=1601;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=AnPJ1qASVCVdjeQFI812UupdYetS4IQzS4F/zsw4sTI=;
 b=kupHa+QkGyxgWSJAzu+SvGCc4csBZNx0fqWohvBPk09SM5jQFpoU3PSCROU3cbXyLfYC8PaKt
 xQQo4LxpI7KAXH4UPwoy++HgoxEnZHtTdk1ocjiJxerO+0m0Sx2wYfm
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series fixes two superblock validation crashes in dm-integrity that
can be triggered by a corrupted or modified on-disk superblock during
target construction or resume:

1. Unaligned sb->recalc_sector when SB_FLAG_RECALCULATING is set with
   block_size > 512 triggers deterministic BUG() crashes in
   add_new_range() (via integrity_recalc() / integrity_recalc_inline())
   and in block_bitmap_op() (directly in dm_integrity_resume() in bitmap
   mode).
2. Inline mode ('I') leaves ic->journal as NULL, yet fails to reject
   SB_FLAG_DIRTY_BITMAP in dm_integrity_ctr() and superblock_changed(),
   triggering a NULL pointer dereference in rw_journal_sectors() on
   resume; replay_journal() also omits an early return for inline mode.

Changes in v3 (addressing Sashiko AI review on v2):
- Patch 1/2: Skip recalc_sector alignment rejection in recovery mode ('R')
  and when reset_recalculate will reset recalc_sector to 0, and zero
  ic->sb->recalc_sector in dm_integrity_resume() when merging saved
  SB_FLAG_RECALCULATING onto an on-disk superblock that lacked it so
  recalculate on inactive recalc_sector and reset_recalculate keep working.
- Patch 2/2: Unchanged.

Changes in v2:
- Patch 1/2: Handled saved SB_FLAG_RECALCULATING flags in
  dm_integrity_resume().

Bin Luo (2):
  dm-integrity: validate recalc_sector alignment in superblock
  dm-integrity: reject dirty bitmap and skip journal replay in inline
    mode

 drivers/md/dm-integrity.c | 40 ++++++++++++++++++++++++++++++++++-----
 1 file changed, 35 insertions(+), 5 deletions(-)

-- 
2.43.0


