From: Ernest Borowski <ernest.borowski.git@proton.me>
Subject: [PATCH v12 00/21] ntfs: delayed allocation accounting and stale
 data fixes
Date: Mon, 21 Dec 2026 09:20:26 +0100
Message-Id: <20261221-b4-ntfs-delalloc-fixes-v12-0-a08e6c1855ee@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/43SwW7cIBAG4FeJfC7JMAxgeup7RDkAM2Rdbe3Id
 lepon33wuZQyyurOQLDp39G89EtMg+ydN8fPrpZLsMyTGM9aPz20OVTHF9FDVwvOgR0WiOqRGp
 cy6JYzvF8nrIqw7ssyqYYmCR4Y01XP7/Ncnuof59fPs/L7/RT8tq0VpHiIirNccyndtXQp5s8y
 vvaCk7Dsk7zn1u2i27Qf1NctAIFHl0BzkJgfrzN0zqNj7+kaykuuGXokMHKFBMo9wCS7xmzYQw
 cMqYyvSc2FF3RRfYM/WMQ9CFDlRHL7Ir3oF3cM3bLHDdlK6Mz1zLPBTPvGbdl+kPGVSYAs4HQB
 6/1nvFfY3xLA54cFxuh3DXVbxh9PJu+MqQFU2afIIQ9E77GhNZUHyKRc8R4NxsNW8ce7x+0BWT
 OFr1En/o7aLPIiMeBdNvkRJ5KQoul0Ba6Xq9/Af4B2NC6AwAA
X-Change-ID: 20261122-b4-ntfs-delalloc-fixes-5ba9d4e97353
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: Christian Brauner <brauner@kernel.org>, Christoph Hellwig <hch@lst.de>, 
 "Darrick J. Wong" <djwong@kernel.org>, ntfs@lists.linux.dev, 
 linux-fsdevel@vger.kernel.org, linux-xfs@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Zhan Xusheng <zhanxusheng1024@gmail.com>, 
 stable@vger.kernel.org, Ernest Borowski <ernest.borowski.git@proton.me>, 
 Baolin Liu <liubaolin@kylinos.cn>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=4729;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=fvBZhahm1ECFnSs+ap5FTFbS/fTs/j34eLnelypwLJ8=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyNh95bl93ME5bR3F/CNfPuzzKbz9vuvP2XlL3TSSRV+
 pa6ycfNHaUsDGJcDLJiiiwd/2+E+IR8+7QsTqsPZg4rE8gQBi5OAZhI0FZGhsUK6865/uPftOia
 yJ/na/XWtG6xY8uUtXN4Y++Z8F2C9THD/0g9AXX9iLWxXmff6H4/lbWexaz90gP1OvNIh6gvt0K
 CeAE=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ntfs does not give back its delayed allocation reservations
(vol->dirty_clusters) on several paths. Under a stress test on a 128 MiB
volume, the free space that statfs() reports falls from 79 MB to zero
in 80 seconds, and writes fail with ENOSPC while $Bitmap is correct.
Buffered writes, write faults, direct I/O and fallocate() into holes can
also show old disk contents.

  1-2                    iomap: let ->punch() take a run of blocks in one
                         call, and add iomap_dirty_folio_range()
  3-8, 12, 15, 18, 19    reservations, delalloc runs and st_blocks
  9-11, 13, 14, 16, 17,
  20, 21                 old disk contents

Patches 1 and 2 are Cc stable because patches 8 and 10 need them.
For XFS and ext4, patch 1 only means fewer ->punch() calls. Patches 7,
15 and 17 do not depend on the others.

The series applies to ntfs-next 2b1076d0909:

  git fetch https://github.com/xerrni/linux.git ntfs-delalloc-fixes-v12

In QEMU with KASAN, lockdep and UBSAN, 1180 of 1236 checks
of the linux-ntfs tests [4] pass [5]. The other failures also happen
without this series. The compressed write fixes [1], the page_mkwrite
patch [2] and the readdir fix in [6] address them.

Patch 17 overlaps with Zhan Xusheng's page_mkwrite patch [2], patches 7
and 8 with patch 9 of my compressed write fixes [1], and patches 5 and
18 with Baolin Liu's large folio v2 [3]. I will rebase on whichever
lands first.

[1] https://lore.kernel.org/all/20261221-b4-ntfs-compress-fix-v5-0-517df975741c@proton.me/
[2] https://lore.kernel.org/all/20261214080449.2666374-1-zhanxusheng1024@gmail.com/
[3] https://lore.kernel.org/all/20261214072818.1026045-1-baolin.liu@linux.dev/
[4] https://github.com/xerrni/linux-ntfs
[5] https://github.com/xerrni/linux-ntfs/actions/runs/50755672156
[6] https://lore.kernel.org/all/20261221-ntfs-metadata-folio-nofs-v4-0-39397c0bd435@proton.me/

---
Changes in v12:
- New patch 19: count the delalloc clusters in all MFT records
  of a file, not only in the last one. st_blocks was too low.
- Patch 20 (was 19): also remember that a cluster can be incomplete when
  dropping the delalloc clusters of a failed write fails.
- Patch 14: do not overflow loff_t in the last page below 8 EiB.
- The other patches are unchanged.
- Link to v11: https://patch.msgid.link/20261221-b4-ntfs-delalloc-fixes-v11-0-b474fb252ff4@proton.me

---
Ernest Borowski (21):
      iomap: punch out a run of clean blocks in one call
      iomap: add a helper to mark a range of a folio dirty
      ntfs: release delalloc reservations cut off by truncate
      ntfs: do not consume delalloc reservations when filling holes
      ntfs: keep delalloc reservations when a cluster allocation fails
      ntfs: release the delalloc reservations of an evicted inode
      ntfs: do not shift the cluster number of a delalloc run on split
      ntfs: punch out the delalloc reservation of a failed buffered write
      ntfs: zero new delalloc clusters even when writeback allocates them
      ntfs: zero the rest of a new cluster after a short buffered write
      ntfs: revalidate a buffered write's mapping after its clusters were allocated
      ntfs: do not subtract allocated delalloc clusters twice
      ntfs: zero a write fault's new cluster before the runlist shows it
      ntfs: allocate delalloc clusters at writeback only for dirty folios
      ntfs: keep the allocation of a named stream on the stream inode
      ntfs: write through the page cache when direct I/O hits a hole
      ntfs: zero a partly initialized cluster before raising initialized_size
      ntfs: check and reserve free clusters in one step
      ntfs: count the delalloc clusters of every attribute extent
      ntfs: zero delalloc clusters that a failure left partly filled
      ntfs: zero the clusters fallocate() adds before the runlist shows them

 fs/iomap/buffered-io.c |  97 ++++--
 fs/ntfs/aops.c         |  12 +-
 fs/ntfs/attrib.c       | 268 +++++++++++++--
 fs/ntfs/attrib.h       |   6 +-
 fs/ntfs/file.c         |  94 ++++--
 fs/ntfs/inode.c        |  28 +-
 fs/ntfs/inode.h        |  18 +
 fs/ntfs/iomap.c        | 872 ++++++++++++++++++++++++++++++++++++++++---------
 fs/ntfs/iomap.h        |  15 +
 fs/ntfs/lcnalloc.c     |  45 ++-
 fs/ntfs/mft.c          |   7 +-
 fs/ntfs/runlist.c      |  22 +-
 fs/ntfs/super.c        |  48 ++-
 fs/ntfs/volume.h       |  30 +-
 include/linux/iomap.h  |   1 +
 15 files changed, 1272 insertions(+), 291 deletions(-)
---
base-commit: 2b1076d090983d56320f6054f2b6c2141997429a
change-id: 20261122-b4-ntfs-delalloc-fixes-5ba9d4e97353

Best regards,
--  
Ernest Borowski <ernest.borowski.git@proton.me>

