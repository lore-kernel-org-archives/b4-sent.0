From: Ernest Borowski <ernest.borowski.git@proton.me>
Subject: [PATCH v3 0/4] fstests: tests for btrfs truncate, nbytes and COW
 direct write fixes
Date: Tue, 08 Dec 2026 02:28:48 +0100
Message-Id: <20261208-btrfs-dio-cow-rewrite-v3-0-2d3a7df21a38@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4WOzY7CMAwGXwXljCE/pQRO+x6rPTSpQ41EgpxsA
 aG+Ow1cuCCOY30ezV1kZMIs9ou7YBwpU4ozmOVC+KGLBwTqZxZa6lZp2YArHDL0lMCnCzBemAp
 CsMbKHVq1NSjm3zNjoOvT+/v34vzvjuhLldWF6zKC4y76oZ4S04HiOiSGiNdSFwPlkvj2TBtVN
 X2rGBUocMb30rQ9BmV/zpxKiqsTilox6ndL+8miQYL0oWm3uOlss3m3TNP0AB1fCSs0AQAA
X-Change-ID: 20261204-btrfs-dio-cow-rewrite-f83809e8173e
To: fstests@vger.kernel.org
Cc: linux-btrfs@vger.kernel.org, Zorro Lang <zlang@kernel.org>, 
 Anand Jain <asj@kernel.org>, Filipe Manana <fdmanana@suse.com>, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=4169;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=zP38DJw8MbS5yBBtS9c+WS7jjE/eIaxUhD7InuqdEYg=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmzx2ACdCcsk0y5I3XwY6vudhWHq2bAN0RZxCVv71Kqts
 lYpPNjRUcrCIMbFICumyNLx/0aIT8i3T8vitPpg5rAygQxh4OIUgInwOzD8ZpG9FqoyM/eh6NLg
 0z0uS8yu/dCf/mHNn80PtELlAqvmuzIybLrunx6+o2PzrReq1px3FONF36qH1M3JYP1oasrJ8m4
 LOwA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Tests for four btrfs kernel patches, sent to linux-btrfs@ as three
separate v4 submissions:

btrfs/366: "btrfs: do not split COW direct writes at old extent
boundaries" [1]. A direct IO rewrite of a fragmented 8 MiB file leaves 8
file extent items instead of 2048, one per 4 KiB block.

generic/819 (was btrfs/367): "btrfs: update nbytes for every round of
btrfs_replace_file_extents()" [2]. Reflinking a range that starts with a
hole onto a file with 32768 extents keeps the right block count.
Nothing in it is specific to btrfs, so it was moved to generic.

btrfs/368: "btrfs: do not enforce qgroup limits on truncate
transactions" [3]. A shrinking truncate near the qgroup limit, followed
by a write past EOF, keeps the right block count.

btrfs/369: "btrfs: keep the size when truncating a compressed inline
extent fails" [3]. A truncate of a compressed inline extent that fails
at the qgroup limit keeps the old size, and no old bytes are readable
past EOF.  The test fails only when the truncate patch above is applied
without this fix.

Tested on btrfs for-next 2375ccb8d8d8 in QEMU, with 16K and 64K nodes
(btrfs-progs 6.17.1): 366, 819 and 368 each fail without their patch and
pass with it, and 369 behaves as described above. Without its patch,
generic/819 reports 29531 blocks instead of 1 with 16K nodes and 25135
with 64K nodes. It passes on XFS. The _fixed_by_kernel_commit hashes get
filled in once the patches are merged.

btrfs/365 is taken by two patches on the list and btrfs/367 became
generic/819, so these are 366, 368 and 369; renumber as needed.

[1] https://patch.msgid.link/20261208-btrfs-cow-dio-extent-split-v4-1-8da2b58f78dd@proton.me
[2] https://patch.msgid.link/20261208-btrfs-replace-extents-nbytes-v4-1-97d44bb7ceb1@proton.me
[3] https://patch.msgid.link/20261208-btrfs-truncate-qgroup-v4-0-e9d91abe72b8@proton.me

---
Changes in v3:
- New btrfs/369 for the compressed inline extent truncate fix.
- generic/819: moved from btrfs/367 (Filipe).  32768 extents made with
  fallocate and punch-alternating, enough to need several transactions
  with 64K nodes; sync before the reflink; _scratch_cycle_mount.
- btrfs/366: _require_odirect, _scratch_cycle_mount and _hexdump
  (Filipe).  Count only leaf items: the count also matched the keys of
  internal nodes, so v2 said 2058 where there are 2048.  An 8M file at
  every block size, _require_fs_space, and dump-tree outside the
  command substitution.
- btrfs/368: $AWK_PROG (Filipe); sync only the scratch filesystem, no
  fsyncs; headroom in steps of one block; _require_fs_space; no
  common/filter.
- Link to v2: https://patch.msgid.link/20261206-btrfs-dio-cow-rewrite-v2-0-0cf467e5a845@proton.me

Changes in v2:
- New btrfs/367 and btrfs/368 for the two nbytes fixes in kernel v3.
- btrfs/366: unmount before each dump-tree, so that it does not read
  stale blocks from the page cache of the block device.
- btrfs/366: write each block with its own pwrite (-b $blksz).
- btrfs/366: skip zoned devices (no preallocation, and the zone append
  size can be smaller than 1M).
- Link to v1: https://patch.msgid.link/20261204-btrfs-dio-cow-rewrite-v1-1-b3cd036def18@proton.me

---
Ernest Borowski (4):
      btrfs: test that a direct IO rewrite does not keep old extent boundaries
      generic: test that a reflink starting with a hole keeps the block count
      btrfs: test a shrinking truncate close to the qgroup limit
      btrfs: test a failed truncate of a compressed inline extent

 tests/btrfs/366       | 116 ++++++++++++++++++++++++++++++++++++++++++++++++++
 tests/btrfs/366.out   |   9 ++++
 tests/btrfs/368       |  68 +++++++++++++++++++++++++++++
 tests/btrfs/368.out   |   2 +
 tests/btrfs/369       |  99 ++++++++++++++++++++++++++++++++++++++++++
 tests/btrfs/369.out   |   2 +
 tests/generic/819     |  62 +++++++++++++++++++++++++++
 tests/generic/819.out |   3 ++
 8 files changed, 361 insertions(+)
---
base-commit: 51346b3cce8c5a8b60b1ad890fa8773b558d0369
change-id: 20261204-btrfs-dio-cow-rewrite-f83809e8173e

Best regards,
--  
Ernest Borowski <ernest.borowski.git@proton.me>

