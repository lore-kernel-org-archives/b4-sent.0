From: Ernest Borowski <ernest.borowski.git@proton.me>
Subject: [PATCH v5 0/4] fstests: tests for btrfs truncate, nbytes and COW
 direct write fixes
Date: Mon, 21 Dec 2026 08:06:39 +0100
Message-Id: <20261221-btrfs-dio-cow-rewrite-v5-0-241007f7ff21@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4XOTU7DMBAF4KtUXjPgvyQuK+6BWDj2uDESdjU2a
 VGVuxOXTQSKWL7Rm0/vxgpSxMKeDzdGOMcSc1pD93BgbrLphBD9mpnksheSaxgrhQI+ZnD5AoQ
 XihUhGGX4EY0YFLL190wY4vXuvr795PI5vqOrDWuN0RaEkWxyUztliqeYnkImSHitrTHFUjN93
 afNokn/rZgFCBiV81z1HoMwL2fKNafHD2RtxSy3Sr+nSODAXdD9gJ01uvutqK1i9hS1KtIrO/g
 ghVV/tuiNIro9Ra9K0FZ2VmknMWyVZVm+ASsBEjLAAQAA
X-Change-ID: 20261204-btrfs-dio-cow-rewrite-f83809e8173e
To: fstests@vger.kernel.org
Cc: linux-btrfs@vger.kernel.org, Zorro Lang <zlang@kernel.org>, 
 Anand Jain <asj@kernel.org>, Filipe Manana <fdmanana@suse.com>, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=3382;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=7GHXlx+K/4hNi/QB7UMdHPoSD42C7tXB3wOnlgBeFLY=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyN8/+9Nj1b8ctnNv8y3+7I+zm3r8taxcxasWrR9w2zN
 3T9t1nD31HKwiDGxSArpsjS8f9GiE/It0/L4rT6YOawMoEMYeDiFICJ6DMwMtx5c/FMsMMcB6m5
 YuFHslr2/bym9PLFpKsy37QsjZcfEZzL8Fcmt7NOsJLJ44L7DbfPBfxiM77/uPDkjtlKixmThS/
 OfMcMAA==
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Tests for four btrfs patches sent to linux-btrfs as three submissions:

  btrfs/366    a direct IO rewrite of a fragmented file is not split at
               the old extent boundaries [1], now in btrfs for-next
  generic/819  reflinking a range that starts with a hole keeps the
               right block count [2] (was btrfs/367; nothing in it is
               btrfs-specific)
  btrfs/368    a truncate near the qgroup limit followed by a write past
               EOF keeps the right block count [3]
  btrfs/369    a truncate of a compressed inline extent that fails at
               the qgroup limit keeps the old size and data [3]; the test
               fails only when the patch that btrfs/368 tests is
               applied without this fix

Tested in QEMU with 16K and 64K nodes. On btrfs for-next 2375ccb8d8d8,
btrfs/366, generic/819 and btrfs/368 fail without their patch and pass
with it. generic/819 also passes on XFS. This version of btrfs/369 fails
with truncate v5 and passes with truncate v6 on for-next fbedd949320.
The _fixed_by_kernel_commit hashes will be filled in once the patches
are merged. btrfs/365 is taken by two patches on the list, so renumber
as needed.

[1] https://patch.msgid.link/20261209-btrfs-cow-dio-extent-split-v6-0-8204ecc8509a@proton.me
[2] https://patch.msgid.link/20261208-btrfs-replace-extents-nbytes-v4-1-97d44bb7ceb1@proton.me
[3] https://patch.msgid.link/20261221-btrfs-truncate-qgroup-v6-0-4b9d44211fbe@proton.me

---
Changes in v5:
- btrfs/369: also check that the file reads back its data right after
  the truncate, not zeroes left in the page cache. The kernel patch
  in truncate v5 failed that, v6 passes [3].
- btrfs/366: fail when the random writes did not fragment the file,
  or when an extent item is missing, instead of passing.
- The other tests are unchanged.
- Link to v4: https://patch.msgid.link/20261215-btrfs-dio-cow-rewrite-v4-0-f4a25a34c2ef@proton.me

Changes in v4:
- generic/819: use _get_file_block_size (Christoph).
- btrfs/368: add _require_btrfs_no_nodatacow. A nodatacow write reuses
  the extents left past EOF, so the test passed without the fix.
- btrfs/369: say in the test that it needs the truncate transaction
  patch to show the bug.
- The patch that btrfs/366 tests is now in btrfs for-next.
- Link to v3: https://patch.msgid.link/20261208-btrfs-dio-cow-rewrite-v3-0-2d3a7df21a38@proton.me

---
Ernest Borowski (4):
      btrfs: test that a direct IO rewrite does not keep old extent boundaries
      generic: test that a reflink starting with a hole keeps the block count
      btrfs: test a shrinking truncate close to the qgroup limit
      btrfs: test a failed truncate of a compressed inline extent

 tests/btrfs/366       | 119 ++++++++++++++++++++++++++++++++++++++++++++++++++
 tests/btrfs/366.out   |   9 ++++
 tests/btrfs/368       |  70 +++++++++++++++++++++++++++++
 tests/btrfs/368.out   |   2 +
 tests/btrfs/369       | 110 ++++++++++++++++++++++++++++++++++++++++++++++
 tests/btrfs/369.out   |   2 +
 tests/generic/819     |  62 ++++++++++++++++++++++++++
 tests/generic/819.out |   3 ++
 8 files changed, 377 insertions(+)
---
base-commit: 51346b3cce8c5a8b60b1ad890fa8773b558d0369
change-id: 20261204-btrfs-dio-cow-rewrite-f83809e8173e

Best regards,
--  
Ernest Borowski <ernest.borowski.git@proton.me>

