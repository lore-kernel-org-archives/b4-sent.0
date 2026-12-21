From: Ernest Borowski <ernest.borowski.git@proton.me>
Subject: [PATCH v7 0/4] btrfs: fix truncates that fail at the qgroup limit
Date: Mon, 21 Dec 2026 09:47:02 +0100
Message-Id: <20261221-btrfs-truncate-qgroup-v7-0-5e1459bbf026@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3XOTWrDMBAF4KsEraNgKfKPuuo9ShYaeRyrEMkdy
 SYl+O6VEgKm4M3AG2Y+3oNFJIeRfRwejHBx0QWfQ3s8MDsaf0Xu+pyZrGQjZNVySDREnmj21iT
 kP1cK88S7sxCYh+qVZfl3Ihzc/el+XV45zvCNNhWsXICJyIGMt2NZvdghEPd4T+VgdDEF+n02W
 1SB3iW6nRKL4hVH3WthAFsJ3edEIQV/uiErJZZ6o4h6T6mzoitpsJZgjZb/lWajSLGnNFlRoHu
 lpBAD4FZZ1/UPb101WHkBAAA=
X-Change-ID: 20261207-btrfs-truncate-qgroup-8311e8314d4c
To: linux-btrfs@vger.kernel.org
Cc: David Sterba <dsterba@suse.com>, Chris Mason <mason@kernel.org>, 
 Qu Wenruo <wqu@suse.com>, Filipe Manana <fdmanana@suse.com>, 
 stable@vger.kernel.org, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=1954;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=o/1KrbuXd0exj6ACEnggL2CmEhtsotNoQm/FYFnjZng=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyN523NmdOOZNz6vj/gzH7F9YJTNzzYw3Cn+PXXKqfJ2
 xgXfp+u0VHKwiDGxSArpsjS8f9GiE/It0/L4rT6YOawMoEMYeDiFICJaK9jZPj8Tmv6eWHX2o7P
 8xN6nhufnL297jW7dU/fXmv+k60LeXwYGdb9qp/Mvne2pU70wyUiPwXjLwdczhA3tW71O8p9Ij7
 iHiMA
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A shrinking truncate that fails with -EDQUOT can leave file extent items
past the new size. A later write past EOF then over-counts nbytes, and
"btrfs check" reports "nbytes wrong". btrfs/232 failed 11 of 360 runs
because of it.

Patch 3 lets the truncate transactions use the global reserve, as unlink
does. Patches 1 and 2 fix two other steps that can still fail,
the truncate of a compressed inline extent and the inode update
in btrfs_setattr(). Patch 4 drops the extents that a failed truncate
left past EOF when the file grows again.

In the fstests series, btrfs/368 tests patch 3 and btrfs/369 tests
patch 1. The other reproducers are in linux-ntfs [1],
tests/btrfs_truncate.sh.

[1] https://github.com/xerrni/linux-ntfs

---
Changes in v7:
- New patch 4, for a bug that is older than this series.
- Patch 1: when the truncate fails, drop the page cache to the end
  of the file, not only the folio at the new size.
- Patch 1: set the new disk_i_size only after the last transaction has
  started.
- Patches 2 and 3: no changes, apart from the context in patch 3.
- Link to v6: https://patch.msgid.link/20261221-btrfs-truncate-qgroup-v6-0-4b9d44211fbe@proton.me

---
Ernest Borowski (4):
      btrfs: keep the size when truncating a compressed inline extent fails
      btrfs: do not fail setattr at the qgroup limit after a size change
      btrfs: do not enforce qgroup limits on truncate transactions
      btrfs: drop extents left past EOF when a NO_HOLES file grows

 fs/btrfs/free-space-cache.c |   2 +-
 fs/btrfs/inode-item.c       |   2 +-
 fs/btrfs/inode-item.h       |   5 ++-
 fs/btrfs/inode.c            | 107 +++++++++++++++++++++++++++++++++++---------
 4 files changed, 93 insertions(+), 23 deletions(-)
---
base-commit: fbedd949320b4a18845522c7d594abe4f3c7e80f
change-id: 20261207-btrfs-truncate-qgroup-8311e8314d4c

Best regards,
--  
Ernest Borowski <ernest.borowski.git@proton.me>

