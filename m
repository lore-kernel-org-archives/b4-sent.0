From: Christopher Lusk <clusk@northecho.dev>
Subject: [PATCH RFC v4 0/3] iomap: don't stop zeroing for a fatal signal
Date: Sat, 12 Dec 2026 08:58:02 -0500
Message-Id: <20261212-b4-ext4-eintr-v4-0-08bf52277046@northecho.dev>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/3XNwQqCQBCA4VdZ5uyEM+vq6ikIeoCu0UHdMfeis
 cpihO8eeCmkzj98/wsmCV4mqNQLgkQ/+XGASmWJgravh7ugd1Ap4JRzIrbYZCjLnKH4YQ7obJG
 7ssssmxwSBY8gnV827wqX8wluiYLeT/MYntsj0pb+cJGQ0LXa1o0uHUlxHMYw99L248FJ3LTIH
 4HTYi8wpmhIU90YU+uUfwn6Wyj3gkbCkk0hudOtlW4vrOv6Bg3rk+I3AQAA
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
 Zhan Xusheng <zhanxusheng1024@gmail.com>, linux-ext4@vger.kernel.org, 
 linux-xfs@vger.kernel.org, linux-fsdevel@vger.kernel.org, 
 linux-mm@kvack.org, gfs2@lists.linux.dev, ntfs3@lists.linux.dev, 
 ntfs@lists.linux.dev, exfat@lists.linux.dev, 
 Christopher Lusk <clusk@northecho.dev>, Sashiko <sashiko-bot@kernel.org>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797083892; l=3493;
 i=clusk@northecho.dev; s=20261128; h=from:subject:message-id;
 bh=ybxwfSfHhCf4+gjjPl6ORwXqpIGwcOQfWhYyYJ3CL98=;
 b=0gcyg0yQ0kQgGgaCzmFKAFNX1GPfIaPT/hGyrsTdF4+s2kqIn78QUJVBZYPauTExmmdziDUyT
 JchDSPcS2HPCjXJfifnQ2UrKVsmsWnnzxnwPipo3BXKHwvb7fSjLNsb
X-Developer-Key: i=clusk@northecho.dev; a=ed25519;
 pk=ZM3GLuxrIQN40dt+s1cLwHjpuFeiMfiEYnQ/qyYhVGo=
X-Endpoint-Received: by B4 Relay for clusk@northecho.dev/20261128 with auth_id=1681
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

With buffered_iomap, a SIGKILLed ext4 truncate can get -EINTR from
iomap zeroing after the new size is recorded, and ext4 reports it as a
filesystem error.

v3 made zeroing ignore fatal signals. But ntfs3 and ntfs zero from
the initialized size up to a write or mmap past it, a range the user
controls, and for mmap under mmap_write_lock (Sashiko). v4 adds
iomap_zero_range_killable() for those two callers, as Christoph
suggested.

Three patches so each bisects; tell me if you'd rather have one.

Michal, ntfs/ntfs3 maintainers: is opting in those two callers enough?

A killed ntfs3 write still leaves i_size grown; Hengyu Liang's
"fs/ntfs3: do not leave the file extended after a short write" fixes
that.

Patch 2 conflicts with Zhan Xusheng's "ntfs: zero up to a page that a
shared mapping makes writable" (v7) at the same iomap_zero_range()
call; keep both changes.

Testing (KVM, aceadbccd428):
- ext4 buffered_iomap: killed truncates and punch complete, e2fsck
  clean, also under KASAN. The fstests reproducer (will be posted)
  fails 10/10 without the series and passes 10/10 with it.
- ntfs3, 640 MiB gap: a /proc/PID/cmdline read (takes mmap_lock)
  returns 4-8 ms after the kill (v3: 180-211 ms); a killed write
  under memory.high=128M peaks at 128 MiB (v3: up to 636 MiB).
- xfs: killed truncate, punch and zero range complete, xfs_repair
  clean. ntfs keeps v3's stale-data fix.
- xfstests truncate lists and quick group (ext4 buffered_iomap, xfs):
  same results as without the series.

The patches and tests were drafted with LLM assistance; I reviewed,
tested and edited them.

---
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
Christopher Lusk (3):
      iomap: add iomap_zero_range_killable()
      ntfs3, ntfs: extend the initialized size with iomap_zero_range_killable()
      iomap: don't stop zeroing for a fatal signal

 fs/iomap/buffered-io.c | 41 +++++++++++++++++++++++++++++++++++------
 fs/iomap/trace.h       |  3 ++-
 fs/ntfs/inode.c        |  8 ++++----
 fs/ntfs3/file.c        |  5 +++--
 include/linux/iomap.h  |  4 ++++
 5 files changed, 48 insertions(+), 13 deletions(-)
---
base-commit: aceadbccd428fb8e6593b27a3091d961f80225d1
change-id: 20261128-b4-ext4-eintr-d876d9f48256

Best regards,
-- 
Christopher Lusk <clusk@northecho.dev>

