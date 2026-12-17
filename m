From: Bin Luo <luob87709@gmail.com>
To: Alasdair Kergon <agk@redhat.com>, Mike Snitzer <snitzer@kernel.org>, 
 Mikulas Patocka <mpatocka@redhat.com>, 
 Benjamin Marzinski <bmarzins@redhat.com>
Cc: dm-devel@lists.linux.dev, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org
Subject: [PATCH v2 0/2] dm-integrity: fix superblock validation crashes on
 ctr and resume
Date: Thu, 17 Dec 2026 13:14:39 +0800
Message-ID: <20261217051439.478-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797484479; l=1899;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=+dwFO3ylG5wK8KrtDGl69e+Pa9FopabCZdPFsEAKiig=;
 b=bXhnX4IDCJG+jY/Zx0W+78C+nV22t2A4PNsO1st7R1Hmz+L/Rp3/BbCBPaLReXjNIGUUjsvzG
 9qBE1LvAbwhCCLggjbwdKwsFvWN/ljlktGlbtoPL888XA8PwWN1Fciq
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series fixes two superblock validation crashes in dm-integrity that
can be triggered by a corrupted or modified on-disk superblock during
target construction or resume:

1. Unaligned sb->recalc_sector when SB_FLAG_RECALCULATING is set (or about
   to be set via saved flags / the "recalculate" option) with
   block_size > 512 triggers deterministic BUG() crashes in
   add_new_range() (via integrity_recalc() / integrity_recalc_inline())
   and in block_bitmap_op() (directly in dm_integrity_resume() in bitmap
   mode).
2. Inline mode ('I') leaves ic->journal as NULL, yet fails to reject
   SB_FLAG_DIRTY_BITMAP in dm_integrity_ctr() and superblock_changed(),
   triggering a NULL pointer dereference in rw_journal_sectors() on
   resume; replay_journal() also omits an early return for inline mode.

Changes in v2:
- Patch 1/2: Address Sashiko AI review by checking (ic->sb->flags | flags)
  in dm_integrity_resume() so saved SB_FLAG_RECALCULATING cannot bypass the
  alignment check when the on-disk superblock has SB_FLAG_RECALCULATING
  clear with an unaligned recalc_sector, and move the dm_integrity_ctr()
  check ahead of ic->recalculate_flag handling so unaligned on-disk
  recalc_sector is also rejected immediately at constructor time when
  "recalculate" is requested.
- Patch 2/2: Unchanged.

Both bugs were reproduced on unmodified v7.4-rc4 KVM (loopback and virtual
NVMe with 64-byte inline metadata) and verified fixed with W=1 builds and
full functional + negative regression tests (including the v2 saved-flags
and recalculate-option bypass cases).

Bin Luo (2):
  dm-integrity: validate recalc_sector alignment in superblock
  dm-integrity: reject dirty bitmap and skip journal replay in inline
    mode

 drivers/md/dm-integrity.c | 33 ++++++++++++++++++++++++++++-----
 1 file changed, 28 insertions(+), 5 deletions(-)

-- 
2.43.0


