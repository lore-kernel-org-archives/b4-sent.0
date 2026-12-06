From: Ernest Borowski <ernest.borowski.git@proton.me>
Subject: [PATCH v3 0/3] btrfs: fix two nbytes over-counts, do not split COW
 direct writes
Date: Sun, 06 Dec 2026 19:14:06 +0100
Message-Id: <20261206-btrfs-cow-dio-extent-split-v3-0-cb9e447989c9@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/43OQQ7CIBQE0KsY1n4FqjW68h7GBR8+FqPQANYa0
 7sLunFlXM5k8jJPlig6Smw3e7JIg0su+BKa+YzpTvkTgTMlM8llKyRfAeZoE+hwB+MC0JjJZ0j
 9xWVQreVGoeBoDCtAH8m68Y0fjp+cbngmnatYF6gSAUbldVerj33qljZE8MWum86lHOLj/XAQ1
 frrzCBAwMZw3JBEibrd9zHk4BdXYvXMIL+p9U9KFoo3eiWw2Sq7xm9qmqYXLh0oi0UBAAA=
X-Change-ID: 20261204-btrfs-cow-dio-extent-split-a6f0dab10bdd
To: linux-btrfs@vger.kernel.org
Cc: David Sterba <dsterba@suse.com>, Chris Mason <mason@kernel.org>, 
 Qu Wenruo <wqu@suse.com>, Filipe Manana <fdmanana@suse.com>, 
 stable@vger.kernel.org, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=3014;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=0Z0vPzDnVwW8GyyOs6GHMHAb/mVv2sCUUoGtgEXQTGA=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmzRpe8/BvLly3w77eU13fvOjoKO49vXJ3YseWbU+KH5+
 sYJpw91d5SyMIhxMciKKbJ0/L8R4hPy7dOyOK0+mDmsTCBDGLg4BWAiLeqMDL3+195/sMqdn3FT
 dEcZ2z1DLg9G9VdNFdy9TJWLC/LO3mb4n7Tjvm3272odmTcpgey3VuUJsRUn2v1Qrnv2u9S9KuI
 3NwA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

v3 adds two nbytes over-count fixes before the direct IO patch of v1
and v2. Both make "btrfs check" report "nbytes wrong" and date back to
commit 2766ff61762c ("btrfs: update the number of bytes used by an
inode atomically").

Patch 1: a reflink whose source starts with a hole drops destination
extents across several transactions; the bytes dropped in a
transaction that inserts no extent were never subtracted.

Patch 2: a shrinking truncate failing with -EDQUOT can leave extent
items past EOF, and a later write past EOF then over-counts nbytes.
btrfs/232 failed 11 of 360 runs without it and 0 of 384 with the
series.

Patch 3: the direct IO change from v2, updated as listed below.

Tests on fstests@: btrfs/366 (patch 3), btrfs/367 (patch 1) and
btrfs/368 (patch 2). Each fails without its patch and passes with it.

Tested on btrfs for-next 14c2fa7e3d in QEMU with KASAN, lockdep and
CONFIG_BTRFS_ASSERT: 953 tests (the quick group without btrfs/142 and
143, which hang here, plus btrfs/366 to 368) across 16 VMs. Only
btrfs/366 to 368 differed between the kernels; no KASAN, lockdep or
assertion reports.

A COW write still stops at a compressed extent and falls back to
buffered IO. A full-block write does not read the old data, so it
could extend past compressed extents. Is that worth a follow-up?

---
Changes in v3:
- New patch 1: update nbytes in every round of
  btrfs_replace_file_extents().
- New patch 2: do not enforce qgroup limits on truncate transactions.
- Patch 3: cap a COW mapping at fs_info->max_extent_size.
- Patch 3: after a short allocation, cap the later mappings of the same
  write at that length (a 128 MiB rewrite into 4 KiB free space holes:
  35318 extent map lookups, against 294169 in v2 and 32768 unpatched).
- Patch 3: cond_resched() in the extent map walk.
- Patch 3: extent counts instead of throughput in the commit message.
- Link to v2: https://patch.msgid.link/20261205-btrfs-cow-dio-extent-split-v2-1-03c41b39af5b@proton.me

Changes in v2:
- Fixes: points to f85781fb505e instead of e9b7b9d9e78e (Qu).
- Shorter commit message; no code change.
- Cc: stable stays at 7.3+ (the patch uses extent map helpers renamed
  in 6.16).
- Rebased onto for-next 14c2fa7e3d.
- Link to v1: https://patch.msgid.link/20261204-btrfs-cow-dio-extent-split-v1-1-7d0b7e2b2bc6@proton.me

---
Ernest Borowski (3):
      btrfs: update nbytes for every round of btrfs_replace_file_extents()
      btrfs: do not enforce qgroup limits on truncate transactions
      btrfs: do not split COW direct writes at old extent boundaries

 fs/btrfs/direct-io.c | 83 ++++++++++++++++++++++++++++++++++++++++++++++++++--
 fs/btrfs/file.c      | 14 +++++++++
 fs/btrfs/inode.c     | 12 ++++++--
 3 files changed, 104 insertions(+), 5 deletions(-)
---
base-commit: 14c2fa7e3ddfa035a7c1521050bd8d94c3d37f05
change-id: 20261204-btrfs-cow-dio-extent-split-a6f0dab10bdd

Best regards,
--  
Ernest Borowski <ernest.borowski.git@proton.me>

