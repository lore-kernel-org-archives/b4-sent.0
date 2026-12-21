From: Ernest Borowski <ernest.borowski.git@proton.me>
Subject: [PATCH v6 0/4] fstests: tests for btrfs truncate, nbytes and COW
 direct write fixes
Date: Mon, 21 Dec 2026 09:47:20 +0100
Message-Id: <20261221-btrfs-dio-cow-rewrite-v6-0-00f4ae09f255@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4XOzU4DIRSG4VtpWHuU3xl05X0YFwwcOpgIDeC0p
 pl7F+pmUjNx+ZHDk/dKCuaAhbwcriTjEkpIsY3h4UDsbOIRIbi2Cad8YJxKmGr2BVxIYNMZMp5
 zqAheC02fUbNRIGl/Txl9uNzct/ffXb6mD7S1Y/1iMgVhyibauT+lHI4hPvmUIeKl9os5lJry9
 y1tYV36r2JhwGAS1lExOPRMv55yqik+fiLpFQvfKsOewoECtV4OIyqjpbpXxFbRe4poCnfCjM5
 zZsSfFrlRmNpTZFO8NFwZIS1Hf6+ojcLZnqJ6i2SUjn70LWerrOv6A4/jGqIGAgAA
X-Change-ID: 20261204-btrfs-dio-cow-rewrite-f83809e8173e
To: fstests@vger.kernel.org
Cc: linux-btrfs@vger.kernel.org, Zorro Lang <zlang@kernel.org>, 
 Anand Jain <asj@kernel.org>, Filipe Manana <fdmanana@suse.com>, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=2306;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=GG7toNryG72vB0JB6TNDOQo84xxcHTCf7GwPJoH+Cno=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyN5zPdAj4tXPTppGGz9iIX21IdSdUUu+aUPgPTXXPnl
 l5qvrSxo5SFQYyLQVZMkaXj/40Qn5Bvn5bFafXBzGFlAhnCwMUpABOZZsnIsKlHVkvbano5q9Ca
 Wbc4zM++/Lvj3IvDC14FPhGeyP3g+zZGhnu8v8omHzwk79m8dj836+a7i1t4g6wOHV0iWXFOQOn
 ZKgYA
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Tests for four btrfs patches:

  btrfs/366    a direct IO rewrite of a fragmented file is not split at
               the old extent boundaries [1], in btrfs for-next
  generic/819  reflinking a range that starts with a hole keeps the
               right block count [2]
  btrfs/368    a truncate near the qgroup limit followed by a write past
               EOF keeps the right block count [3]
  btrfs/369    a truncate of a compressed inline extent that fails at
               the qgroup limit keeps the old size and data [3]

Each test fails without its patch and passes with it, with 16K and 64K
nodes. generic/819 also passes on XFS. The _fixed_by_kernel_commit
hashes will be filled in once the patches are merged.

[1] https://patch.msgid.link/20261209-btrfs-cow-dio-extent-split-v6-0-8204ecc8509a@proton.me
[2] https://patch.msgid.link/20261208-btrfs-replace-extents-nbytes-v4-1-97d44bb7ceb1@proton.me
[3] https://patch.msgid.link/20261221-btrfs-truncate-qgroup-v7-0-5e1459bbf026@proton.me

---
Changes in v6:
- btrfs/368: write the block at the new EOF with one write call. With
  64K blocks, xfs_io split it into several.
- btrfs/369: correct the comment on which kernels fail it.
- The other tests are unchanged.
- Link to v5: https://patch.msgid.link/20261221-btrfs-dio-cow-rewrite-v5-0-241007f7ff21@proton.me

---
Ernest Borowski (4):
      btrfs: test that a direct IO rewrite does not keep old extent boundaries
      generic: test that a reflink starting with a hole keeps the block count
      btrfs: test a shrinking truncate close to the qgroup limit
      btrfs: test a failed truncate of a compressed inline extent

 tests/btrfs/366       | 119 ++++++++++++++++++++++++++++++++++++++++++++++++++
 tests/btrfs/366.out   |   9 ++++
 tests/btrfs/368       |  72 ++++++++++++++++++++++++++++++
 tests/btrfs/368.out   |   2 +
 tests/btrfs/369       | 111 ++++++++++++++++++++++++++++++++++++++++++++++
 tests/btrfs/369.out   |   2 +
 tests/generic/819     |  62 ++++++++++++++++++++++++++
 tests/generic/819.out |   3 ++
 8 files changed, 380 insertions(+)
---
base-commit: 51346b3cce8c5a8b60b1ad890fa8773b558d0369
change-id: 20261204-btrfs-dio-cow-rewrite-f83809e8173e

Best regards,
--  
Ernest Borowski <ernest.borowski.git@proton.me>

