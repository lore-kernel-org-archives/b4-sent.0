From: Ernest Borowski <ernest.borowski.git@proton.me>
Subject: [PATCH v3 0/6] ntfs: compressed write fixes
Date: Fri, 11 Dec 2026 23:31:18 +0100
Message-Id: <20261211-b4-ntfs-compress-fix-v3-0-bb0a356aa6e2@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WPQQ7CIBBFr2JYOwq0FuvKexgXgFOLiWAYJBrTu
 wt140KXf+bPy5sXI4wOie0WLxYxO3LBl9AsF8yO2p8R3KlkJrnshJACTAs+DQQ2XG8RiWBwD5D
 YDUKppuVSsXJaNmU8Yw/HT6a7uaBNlVUbRhOCidrbsY4qcj1zPT5SLYyOUojPWSyLCvo4SMF/O
 2QBHLBVtjM9131z2t9iSMGvrsiqQ5bfkD+PZFkgm63uuy1vN1qrb8g0TW/dAh33MAEAAA==
X-Change-ID: 20261121-b4-ntfs-compress-fix-2e6f17734027
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, stable@vger.kernel.org, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=4927;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=fOgj9WZ+LW3/KzGCVOf6a/9BEpomrphQI+uxHWdFOz4=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyZym1n/708vGCD1Kk2ToPV3RO+rDOb9elrcoMYj96P7
 fUTrrR97ShlYRDjYpAVU2Tp+H8jxCfk26dlcVp9MHNYmUCGMHBxCsBExHUZ/udnSrPUffkl1ix7
 xPn8iS+rnsz8Z/z25/Et7x7G9G53mLOWkeHSKS4BO30ejYXMf9YYa+h9meD1UXnL71t10YY75hY
 dP8wEAA==
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Writing to a compressed file on a volume whose free space is fragmented
overwrote other files, directory index blocks and MFT records.
ntfs_write_cb() asked for one contiguous run, got a shorter one, and
still wrote the whole compression block there (patch 1). Testing
patch 1 found two more bugs. Files could not be created in a compressed
directory (patch 2), and an extending write read the pages past
the initialized size out of the compressed data and failed with -EIO
(patch 3).

Patches 4 to 6 fix the accounting and the error paths of ntfs_write_cb()
and of hole punches. Compressed writes allocated as if they consumed
a delayed allocation reservation, which dropped other files'
reservations and let their writeback fail with -ENOSPC. A failure after
the old compression block was punched lost the block. A hole punch whose
mapping pairs could not be written left the hole in the in-memory
runlist only, so the range read as zeroes until the inode was read from
disk again. This hit fallocate(FALLOC_FL_PUNCH_HOLE) and compressed
writes of zeroes alike.

The reproducers are in https://github.com/xerrni/linux-ntfs:
tests/ntfs_compressed_frag_write.sh, tests/ntfs_compressed_dir.sh,
tests/ntfs_compressed_stages.sh, tests/ntfs_compressed_write_errors.sh
and tests/ntfs_punch_hole_errors.sh.

They fail on ntfs-next. With this series all five pass on a kernel with
KASAN, lockdep and UBSAN, with 512-byte and 4 KiB clusters, and the hole
punch also with 16 KiB and 64 KiB clusters. They cover
the fragmented-volume write (kernel driver alone, and appending
to a file ntfs-3g created), operations in a compressed directory,
a buffered write that holds the free space next to a compressed write,
and allocation failures injected with fail-nth at every fault site
of a compressed overwrite, a compressed write of zeroes and a hole
punch. The files read back intact in ntfs, ntfs-3g and ntfs3, and ntfsck
-n reports no errors. The one check that still fails is the dmesg check
in ntfs_compressed_frag_write.sh. Reading the files back in ntfs3 hits
a double unlock in ntfs3's ntfs_readdir(). [1] fixes that bug and is now
in vfs.fixes.

This series and v9 of my delalloc series [2] each apply to ntfs-next and
merge without conflicts, but the merged tree does not build.
Patch 6 removes ntfs_rl_punch_hole(), which patch 8 of the delalloc
series calls. I will rebase whichever of the two goes in second.

[1] https://lore.kernel.org/all/tencent_DEBEA5691557400C67C2D73D54FA91054305@qq.com/
[2] https://lore.kernel.org/all/20261211-b4-ntfs-delalloc-fixes-v9-0-989a44664d2d@proton.me/

---
Changes in v3:
- Patch 1: each run gets its own bio, and the bios are chained and
  submitted before a single wait instead of a wait after each run. All
  five reproducers give the same results as in v2.
- Link to v2: https://patch.msgid.link/20261211-b4-ntfs-compress-fix-v2-0-58a968045aa7@proton.me

Changes in v2:
- Patch 3: check the sizes before the two GFP_NOFS allocations and
  return zeroes when a read is entirely past the initialized size,
  so that path cannot fail with -ENOMEM.
- Patch 4: unchanged. Baolin Liu's large folio series has the same
  change, and he will drop it from his v2.
- Patch 5: the replacement is now a helper,
  ntfs_attr_replace_clusters(), which punches with a new variant
  of ntfs_rl_punch_hole() that keeps the old runlist intact
  for the caller, so the runlist is no longer copied. It passes
  ni->runlist.count instead of counting the runs (Hyunchul Lee).
  It returns -EIO, as before, if the runlist is missing or the first vcn
  of the range is not in it.
- New patch 6: ntfs_non_resident_attr_punch_hole() uses the same helper
  (Hyunchul Lee). New reproducer: tests/ntfs_punch_hole_errors.sh.
- Not tested: the error path where the old mapping pairs cannot
  be written back either.
- Link to v1: https://patch.msgid.link/20261210-b4-ntfs-compress-fix-v1-0-e47c6b90a93d@proton.me

---
Ernest Borowski (6):
      ntfs: allocate and write a compression block run by run
      ntfs: allow index root resizes in compressed directories
      ntfs: read pages past the initialized size of a compressed file as zeroes
      ntfs: do not consume delalloc reservations for compressed writes
      ntfs: keep the old compression block until the new one is in place
      ntfs: restore the runlist when a hole punch cannot be written

 fs/ntfs/attrib.c   | 145 +++++++++++++++++++++++++++-----------
 fs/ntfs/attrib.h   |   2 +
 fs/ntfs/compress.c | 200 ++++++++++++++++++++++++++++++++++++-----------------
 fs/ntfs/runlist.c  |  22 ++++--
 fs/ntfs/runlist.h  |   6 +-
 5 files changed, 262 insertions(+), 113 deletions(-)
---
base-commit: 188f19c76d418eae9e2f6064ec24f91fbf9aa786
change-id: 20261121-b4-ntfs-compress-fix-2e6f17734027

Best regards,
--  
Ernest Borowski <ernest.borowski.git@proton.me>

