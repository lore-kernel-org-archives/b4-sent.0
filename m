From: Bin Luo <luob87709@gmail.com>
To: Alasdair Kergon <agk@redhat.com>, Mike Snitzer <snitzer@kernel.org>, 
 Mikulas Patocka <mpatocka@redhat.com>, 
 Benjamin Marzinski <bmarzins@redhat.com>
Cc: dm-devel@lists.linux.dev, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org
Subject: [PATCH 0/2] dm-integrity: fix superblock validation crashes on ctr
 and resume
Date: Thu, 17 Dec 2026 12:41:44 +0800
Message-ID: <20261217044144.492-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797482504; l=1249;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=fbX05bX9cLznbUbEpaQQtmcljEz0rJqvYjssCsfrHTI=;
 b=AW9Cmco9SML1Aw6JD+K3CV7v8bkSaRk0pOjDPUveBIqvag5Zgd+tq5rnmw9BuddjEz0xDit/R
 vpOdq2/nmg0DImhhDxfwV4GSnvF80L62UMC99Is666tozMPDbSbfk5L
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

Both bugs were reproduced on unmodified v7.4-rc4 KVM (loopback and virtual
NVMe with 64-byte inline metadata) and verified fixed with W=1 builds and
full functional + negative regression tests.

Bin Luo (2):
  dm-integrity: validate recalc_sector alignment in superblock
  dm-integrity: reject dirty bitmap and skip journal replay in inline
    mode

 drivers/md/dm-integrity.c | 33 ++++++++++++++++++++++++++++-----
 1 file changed, 28 insertions(+), 5 deletions(-)

-- 
2.43.0


