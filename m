From: Christopher Lusk <clusk@northecho.dev>
Subject: [PATCH v6 0/4] iomap: don't stop zeroing for a fatal signal unless
 requested
Date: Thu, 17 Dec 2026 08:34:54 -0500
Message-Id: <20261217-b4-ext4-eintr-v6-0-f54730d2cbb5@northecho.dev>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/3XMS2qEQBAA0Ks0tbZCV/XfVe4xZKF2GXujoNJMG
 Lz7QDYRMQd47wWbrEU2aNULVqllK8sMrfKNgmHq5m/BkqFVwJo9EUfsLcpztyhl3lfMMficRhv
 ZeWgUTGXbl/Xnt6sErXr8JyshYR5M7HqTMkn4nJd1n2SYlo8sFb4aBZX/BtbhOjBqdGSo653rj
 Oa7wZyHdB0MEiZ2QXw2Q5TxbrCngfg6WNSoYz865hC09XeDOw/2OjjUGG3gHK1LlPJ1OI7jDY4
 9Cs6mAQAA
X-Change-ID: 20261128-b4-ext4-eintr-d876d9f48256
To: Christian Brauner <brauner@kernel.org>, Theodore Ts'o <tytso@mit.edu>, 
 Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Konstantin Komarov <almaz.alexandrovich@paragon-software.com>
Cc: Christoph Hellwig <hch@infradead.org>, Michal Hocko <mhocko@suse.com>, 
 Andreas Dilger <adilger.kernel@dilger.ca>, 
 Baokun Li <libaokun@linux.alibaba.com>, Jan Kara <jack@suse.cz>, 
 Ojaswin Mujoo <ojaswin@linux.ibm.com>, 
 "Ritesh Harjani (IBM)" <ritesh.list@gmail.com>, 
 Zhang Yi <yi.zhang@huawei.com>, Carlos Maiolino <cem@kernel.org>, 
 Andreas Gruenbacher <agruenba@redhat.com>, 
 Sungjong Seo <sj1557.seo@samsung.com>, Yuezhang Mo <yuezhang.mo@sony.com>, 
 Zhan Xusheng <zhanxusheng1024@gmail.com>, Jonathan Corbet <corbet@lwn.net>, 
 linux-ext4@vger.kernel.org, linux-xfs@vger.kernel.org, 
 linux-fsdevel@vger.kernel.org, linux-mm@kvack.org, 
 linux-doc@vger.kernel.org, gfs2@lists.linux.dev, ntfs3@lists.linux.dev, 
 ntfs@lists.linux.dev, exfat@lists.linux.dev, 
 Christopher Lusk <clusk@northecho.dev>, Christoph Hellwig <hch@lst.de>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797514504; l=4901;
 i=clusk@northecho.dev; s=20261128; h=from:subject:message-id;
 bh=+2rgQR01b8EWNpnZ87WCmzwcO56XTfIt+c5A1F2Lslc=;
 b=/Y3gHOwlpIfz7MCi4HlT/FjXHzBQCQ3QhK4fNsj2YP7X3CQHM8aAh6FbGGlwMqPniv0CH0VCM
 OFqDAzPZFHqAmQwxKW5CR3h5z5+t5LS9EJj30iw4QobymIbYaAhG0PR
X-Developer-Key: i=clusk@northecho.dev; a=ed25519;
 pk=ZM3GLuxrIQN40dt+s1cLwHjpuFeiMfiEYnQ/qyYhVGo=
X-Endpoint-Received: by B4 Relay for clusk@northecho.dev/20261128 with auth_id=1681
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

With buffered_iomap, a SIGKILLed ext4 truncate can get -EINTR from
iomap zeroing after the new size is recorded, and ext4 reports it as a
filesystem error.

iomap_zero_range() now takes a flags argument, and iomap_write_begin()
stops for a fatal signal only when IOMAP_KILLABLE is set. Buffered
writes and unshares always set it. Three zeroing callers pass it,
because the user controls how much they zero: ntfs3's
ntfs_extend_initialized_size() and punch head, and ntfs's
__ntfs_extend_initialized_size(). All other zeroing, including XFS,
becomes unkillable.

Michal Hocko, ntfs/ntfs3 maintainers: is opting in those three callers
enough?

linux-next (next-20261216) has three more iomap_zero_range() callers
that need the new argument: two behind ntfs_zero_range_unkillable(),
which can then drop its worker, and one in exfat_finish_dio_gap(). I'd
pass 0 in all three. exfat maintainers: that zeroing runs after the
direct write has completed, over a range the user controls. Should it
stay unkillable?

Patches 1 and 3 conflict with Zhan Xusheng's "ntfs: zero up to a page
that a shared mapping makes writable" (v9) at one iomap_zero_range()
call; keep both changes.

Testing (KVM, ext4 dev aceadbccd428):
- ext4 buffered_iomap: generic/816 fails 10/10 without the series and
  passes 10/10 with it; killed truncates and punch leave e2fsck clean,
  also under KASAN.
- ntfs3: a killed punch that zeroes 640 MiB exits 3-7 ms after the
  kill (v4: 152-160 ms). The killed write and mmap results match v4.
- xfs: killed truncate, punch and zero range complete, xfs_repair
  clean.
- xfstests truncate lists and quick group (ext4 buffered_iomap, xfs):
  same results as without the series.

The patches and tests were drafted with LLM assistance; I reviewed,
tested and edited them.

---
Changes in v6:
- Patch 4: add "unless requested" to the subject (Christoph Hellwig).
- Add Reviewed-by tags; drop RFC.
- Link to v5: https://lore.kernel.org/r/20261214-b4-ext4-eintr-v5-0-8472d845919d@northecho.dev

Changes in v5:
- iomap_zero_range() takes a flags argument, with a WARN_ON_ONCE() for
  flags it doesn't allow; iomap_zero_range_killable() is gone
  (Christoph Hellwig).
- Writes and unshares set IOMAP_KILLABLE, so the check tests only that
  flag (Christoph Hellwig).
- ntfs3: the punch head passes IOMAP_KILLABLE (Sashiko).
- Link to v4: https://lore.kernel.org/r/20261212-b4-ext4-eintr-v4-0-08bf52277046@northecho.dev

Changes in v4:
- Add iomap_zero_range_killable() for ntfs3 and ntfs (Sashiko,
  Christoph Hellwig).
- Split into three patches; shorter commit messages.
- Link to v3: https://lore.kernel.org/r/20261209-b4-ext4-eintr-v3-1-9257e6d3c8ef@northecho.dev

Changes in v3:
- Drop iomap_zero_range_nosigcheck() and the ext4 patch: zeroing no
  longer stops at iomap_write_begin()'s fatal signal check, and writes
  and unshares keep it (Christoph Hellwig, Zhang Yi). Now a single
  iomap patch.
- An fstests reproducer, posted separately.
- Link to v2: https://lore.kernel.org/r/20261207-b4-ext4-eintr-v2-0-5131ab55a302@northecho.dev

Changes in v2:
- Add iomap_zero_range_nosigcheck() and use it for ext4's EOF zeroing
  after a truncate-down has committed, instead of hiding the error in
  __ext4_std_error() (Sashiko review); a truncate-up or same-size
  truncate that gets the -EINTR now returns it without reporting it. Now
  a two-patch series with new recipients.
- v1 described the interrupted path as truncate-up; a truncate in any
  direction whose EOF isn't block-aligned is affected.
- Link to v1: https://lore.kernel.org/r/20261128-b4-ext4-eintr-v1-1-dc38ab39d1e7@northecho.dev

---
Christopher Lusk (4):
      iomap: add a flags argument to iomap_zero_range()
      iomap: add IOMAP_KILLABLE
      ntfs3, ntfs: pass IOMAP_KILLABLE when zeroing from the initialized size
      iomap: don't stop zeroing for a fatal signal unless requested

 Documentation/filesystems/iomap/design.rst     |  6 ++++++
 Documentation/filesystems/iomap/operations.rst | 10 +++++-----
 fs/ext4/inode.c                                |  2 +-
 fs/gfs2/bmap.c                                 |  2 +-
 fs/iomap/buffered-io.c                         | 16 ++++++++++------
 fs/iomap/trace.h                               |  3 ++-
 fs/ntfs/file.c                                 |  4 ++--
 fs/ntfs/inode.c                                |  3 ++-
 fs/ntfs/iomap.c                                |  2 +-
 fs/ntfs3/file.c                                |  8 +++++---
 fs/xfs/xfs_iomap.c                             |  2 +-
 include/linux/iomap.h                          |  4 +++-
 12 files changed, 39 insertions(+), 23 deletions(-)
---
base-commit: aceadbccd428fb8e6593b27a3091d961f80225d1
change-id: 20261128-b4-ext4-eintr-d876d9f48256

Best regards,
-- 
Christopher Lusk <clusk@northecho.dev>

