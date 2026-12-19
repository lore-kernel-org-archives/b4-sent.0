From: Bin Luo <luob87709@gmail.com>
To: Alasdair Kergon <agk@redhat.com>, Mike Snitzer <snitzer@kernel.org>, 
 Mikulas Patocka <mpatocka@redhat.com>, 
 Benjamin Marzinski <bmarzins@redhat.com>
Cc: Kees Cook <kees@kernel.org>, dm-devel@lists.linux.dev, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org
Subject: [PATCH v4 0/2] dm-integrity: fix superblock validation crashes on
 ctr and resume
Date: Sat, 19 Dec 2026 13:11:02 +0800
Message-ID: <20261219051102.505-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797657062; l=2380;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=tpzCQ7uX3gyYQ967mx+xBQn1LsOGkr6hAOS/uB2gGvE=;
 b=NZccI061AeZAm4JO1if+Wnuo3q119jSZCk1qJ8p3gx64roObFNf8wuGdOoR13ujaUx7PfReji
 svVXNxfRmNMCpBkqCBxCWlyNfyiH/GuNw4NCpDjuhLkls+bFpS77FD9
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series (based on linux-next) fixes two superblock validation crashes
in dm-integrity that can be triggered by a corrupted or modified on-disk
superblock during target construction or resume:

1. Unaligned sb->recalc_sector when SB_FLAG_RECALCULATING is set with
   block_size > 512 triggers deterministic BUG() crashes in
   add_new_range() (via integrity_recalc() / integrity_recalc_inline())
   and in block_bitmap_op() (directly in dm_integrity_resume() in bitmap
   mode).
2. Inline mode ('I') leaves ic->journal as NULL, yet fails to reject
   SB_FLAG_DIRTY_BITMAP in dm_integrity_ctr() and superblock_changed(),
   triggering a NULL pointer dereference in rw_journal_sectors() on
   resume; replay_journal() also omits an early return for inline mode.

Changes in v4 (addressing feedback from Kees Cook and Sashiko):
- Rebased onto linux-next.
- Patch 1/2:
  - Extract dm_integrity_recalc_sector_unaligned() and use it in both
    dm_integrity_ctr() and dm_integrity_resume(), closing the
    SB_FLAG_DIRTY_BITMAP + reset_recalculate + disabled-HMAC gap in
    dm_integrity_ctr().
  - Run the alignment check in dm_integrity_resume() before sync_rw_sb()
    so a rejected superblock is never written back with
    SB_FLAG_DISCARD_KEYED.
- Patch 2/2:
  - Update the commit message per Kees Cook to use a superblock write
    error (rather than a superblock read error, which superblock_changed()
    now skips after commit fc79aeb86a2c) for the replay_journal() NULL
    dereference trigger.
  - Fix the inaccurate ic->journal_section_sectors description in the
    commit message (no code change in Patch 2/2).

Changes in v3:
- Patch 1/2: Skip recalc_sector alignment rejection in recovery mode ('R')
  and when reset_recalculate resets recalc_sector to 0, and zero
  ic->sb->recalc_sector in dm_integrity_resume() when merging saved
  SB_FLAG_RECALCULATING onto an on-disk superblock that lacked it.
- Patch 2/2: Unchanged.

Changes in v2:
- Patch 1/2: Handled saved SB_FLAG_RECALCULATING flags in
  dm_integrity_resume().

Bin Luo (2):
  dm-integrity: validate recalc_sector alignment in superblock
  dm-integrity: reject dirty bitmap and skip journal replay in inline
    mode

 drivers/md/dm-integrity.c | 49 +++++++++++++++++++++++++++++++++++----
 1 file changed, 44 insertions(+), 5 deletions(-)

-- 
2.43.0


