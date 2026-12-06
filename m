From: Ernest Borowski <ernest.borowski.git@proton.me>
Subject: [PATCH v2 0/3] btrfs: tests for nbytes and COW direct write
 fragmentation fixes
Date: Sun, 06 Dec 2026 19:15:27 +0100
Message-Id: <20261206-btrfs-dio-cow-rewrite-v2-0-0cf467e5a845@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4WOQQ6CMBBFr0K6dpQWg+jKexgWtExhTGzJtAKGc
 HcpHsDl+/n/5S8iIBMGccsWwThSIO82UIdMmL5xHQK1GwuVq1Kq/Aw6sg3QkgfjJ2CcmCKCrYo
 qv2IlLwWKbTswWpp376P+cXjrJ5qYZKmhm4CguXGmT5Fn6sidrGdwOMfU6ClEz5/92iiT6d+LU
 YIEXZg2L8oWrazuA/vo3fGFol7X9QtHvaqc7gAAAA==
X-Change-ID: 20261204-btrfs-dio-cow-rewrite-f83809e8173e
To: fstests@vger.kernel.org
Cc: linux-btrfs@vger.kernel.org, Zorro Lang <zlang@kernel.org>, 
 Anand Jain <asj@kernel.org>, Filipe Manana <fdmanana@suse.com>, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=2177;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=KivFoQIpmobTJwC3aDrgVVFDx51EypHZKy1Cjq1KOTY=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmzRZfY2tntCuaf8jhBc1LDq9JEShoPNm/a8fPP/fGvGn
 m9NjZMXd5SyMIhxMciKKbJ0/L8R4hPy7dOyOK0+mDmsTCBDGLg4BWAiiraMDEu7vZPD1BJdF/ja
 TXFVOhZwq15cU/i4Y+OSOJdKE5FPqxj+56gZO024zbYzT+n6GR/7jM9nzF0+rThYaV2sf6jpnLk
 FBwA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Tests for the kernel series v3 on linux-btrfs@ ("btrfs: fix two nbytes
over-counts, do not split COW direct writes"):
https://lore.kernel.org/all/20261206-btrfs-cow-dio-extent-split-v3-0-cb9e447989c9@proton.me/

btrfs/366 (v2, kernel patch 3): a direct IO rewrite of a fragmented
file leaves 8 file extent items instead of 2058.

btrfs/367 (new, kernel patch 1): a reflink starting with a hole over
8000 small extents keeps the right block count.

btrfs/368 (new, kernel patch 2): a shrinking truncate near the qgroup
limit, followed by a write past EOF, keeps the right block count.

Tested on btrfs for-next 14c2fa7e3d with KASAN and lockdep, 3 runs per
test and kernel: all three fail without the kernel series and pass
with it. The _fixed_by_kernel_commit hashes get filled in once the
patches are merged.

btrfs/365 is taken by two patches on the list, so these are 366 to
368; renumber as needed.

---
Changes in v2:
- New btrfs/367 and btrfs/368 for the two nbytes fixes in kernel v3.
- btrfs/366: unmount before each dump-tree, so that it does not read
  stale blocks from the page cache of the block device.
- btrfs/366: write each block with its own pwrite (-b $blksz).
- btrfs/366: skip zoned devices (no preallocation, and the zone append
  size can be smaller than 1M).
- Link to v1: https://patch.msgid.link/20261204-btrfs-dio-cow-rewrite-v1-1-b3cd036def18@proton.me

---
Ernest Borowski (3):
      btrfs: test that a direct IO rewrite does not keep old extent boundaries
      btrfs: test that a reflink starting with a hole keeps nbytes right
      btrfs: test a shrinking truncate close to the qgroup limit

 tests/btrfs/366     | 113 ++++++++++++++++++++++++++++++++++++++++++++++++++++
 tests/btrfs/366.out |   7 ++++
 tests/btrfs/367     |  58 +++++++++++++++++++++++++++
 tests/btrfs/367.out |   3 ++
 tests/btrfs/368     |  65 ++++++++++++++++++++++++++++++
 tests/btrfs/368.out |   2 +
 6 files changed, 248 insertions(+)
---
base-commit: 71641219a506ac62bfa231592394265ca812670e
change-id: 20261204-btrfs-dio-cow-rewrite-f83809e8173e

Best regards,
--  
Ernest Borowski <ernest.borowski.git@proton.me>

