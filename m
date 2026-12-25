From: Daejun Park <daejun7.park@samsung.com>
Subject: [PATCH fstests 0/6] fstests: test growing the realtime section
Date: Fri, 25 Dec 2026 09:18:17 +0900
Message-Id: <20261225-xfs-growfs-rt-test-v1-0-8a91d7182578@samsung.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAEm2LWsC/x2MOwqAQAwFryKpDWjE71XEQtasplFJFhXEu7taD
 QPz3g3GKmzQJTcoH2KyrVHyNAG3jOvMKFN0oIyqnKjEyxvOup0RGjCwBWwKVzaeWq5dBnG4K3u
 5/tMevH2NwfA8L2Z3c1ptAAAA
To: Zorro Lang <zlang@kernel.org>, fstests@vger.kernel.org
Cc: linux-xfs@vger.kernel.org, "Darrick J. Wong" <djwong@kernel.org>, 
 Christoph Hellwig <hch@lst.de>, Dave Chinner <dgc@kernel.org>, 
 pdaejun@gmail.com, Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798157897; l=1911;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=TkGCpCRIBG2MI8xOnnnmNvmmjpoOiBWsEMIN3NT5MS8=;
 b=r1OUDolag8GHMkuAS0cpguQ+BL/OZZq+wiJ9J4oSFRpAxK09qWoQCbmDOwAk5ev6VbGPDv9Sw
 Ctmt0qCwZlmBFL38ZxSYqZ2uK8KawDLk2D0yE8UoJ1ZB2ufgk0w5M23
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

These tests cover bugs that the kernel series "xfs: fix failure and size
handling in realtime growfs" [1] fixes. Patch 1 fixes a bug in xfs/185.
Patch 2 adds helpers for realtime filesystems on loop devices.

The tests cover kernel patches 1, 3, 4, 6, 7, 8 and 10. Kernel patches 2
and 9 need fault injection, and 5 and 11 a race. The size in patch 12
wraps with a realtime bitmap of 4GiB, which takes too long to write.

Each new test passes with the kernel series and fails if one of its
kernel patches is reverted. For kernel patch 3, that needs KASAN.
xfs/848 and xfs/849 can crash an unfixed kernel. All new tests except
xfs/847 need an mkfs.xfs with metadir support. xfs/843 needs
SCRATCH_RTDEV.

[1] https://lore.kernel.org/r/20261225-xfs-growfs-rt-fixes-v1-0-57918f3ac3bc@samsung.com

---
Daejun Park (6):
      xfs/185: fix the device number checks
      common/xfs: add helpers to mount a realtime filesystem on loop devices
      xfs: test the superblocks after a realtime growfs
      xfs: test realtime growfs with realtime groups
      xfs: test shutdown while growfs adds a realtime group
      xfs: test realtime growfs with a too large rt extent size

 common/xfs        | 44 ++++++++++++++++++++++++++++
 tests/xfs/185     | 49 +++++++++++--------------------
 tests/xfs/843     | 44 ++++++++++++++++++++++++++++
 tests/xfs/843.out |  2 ++
 tests/xfs/847     | 53 ++++++++++++++++++++++++++++++++++
 tests/xfs/847.out |  2 ++
 tests/xfs/848     | 67 +++++++++++++++++++++++++++++++++++++++++++
 tests/xfs/848.out |  2 ++
 tests/xfs/849     | 86 +++++++++++++++++++++++++++++++++++++++++++++++++++++++
 tests/xfs/849.out |  2 ++
 10 files changed, 318 insertions(+), 33 deletions(-)
---
base-commit: 51346b3cce8c5a8b60b1ad890fa8773b558d0369
change-id: 20261225-xfs-growfs-rt-test-83c58f29e7c0

Best regards,
-- 
Daejun Park <daejun7.park@samsung.com>

