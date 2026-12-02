From: Karthick Kumaran <karthickkumaran.asv@gmail.com>
Subject: [PATCH 0/2] btrfs: fix lost inode->flags updates against
 compressed writeback
Date: Tue, 01 Dec 2026 16:34:42 -0800
Message-Id: <20261201-btrfs-inode-flags-race-v1-0-94aebc02daa1@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXM0QqDIBjF8VeJ73qClibtVUYXn3pswqpN2xhE7
 z5Zl78D579TQU4odG12yvikktalQl0a8ndeJogUqqmVba9aqYTbciwiLWuAiA+eisjsIbTs2cX
 IttOO6vmZEdP3H76NpzNe79rfzpEcFwi/znParo2GBrcGYTC6ByN0XurAGKyDsdbIjqNiR+Nx/
 ADcKYgLswAAAA==
X-Change-ID: 20261201-btrfs-inode-flags-race-406abffa734b
To: David Sterba <dsterba@suse.com>, Chris Mason <mason@kernel.org>, 
 Nick Terrell <terrelln@fb.com>, Anand Jain <anand.jain@oracle.com>, 
 Boris Burkov <boris@bur.io>, Leo Martins <loemra.dev@gmail.com>
Cc: linux-btrfs@vger.kernel.org, 
 Karthick Kumaran <karthickkumaran.asv@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796171691; l=2179;
 i=karthickkumaran.asv@gmail.com; s=20261201; h=from:subject:message-id;
 bh=tYuNJiIaFk7sYFHjjwx0D51JFo9id10TbEyaCmkWCq0=;
 b=tHgborBsn/bnZoxPnCvpVAqJ2PZbp+FNZQd2Ob6hLlIZUqYWLW6wxkCVUQxujR8h54Wn67yIa
 RU9m2FwOOCRDiEYKypASHsT2rYz/b7hcJ7KhwEGr9pV46+9xJYtRau7
X-Developer-Key: i=karthickkumaran.asv@gmail.com; a=ed25519;
 pk=HwK16Nrj8POCgNqn86RsHS7oXoo+y5CTJNTtHf95UBQ=
X-Endpoint-Received: by B4 Relay for karthickkumaran.asv@gmail.com/20261201 with auth_id=1715
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

compress_file_range() sets BTRFS_INODE_NOCOMPRESS from a writeback worker
with a plain read-modify-write of inode->flags, while btrfs_fileattr_set()
samples inode->flags, starts a transaction, and then stores its whole local
copy back.  Either update can overwrite the other.

Patch 1 adds btrfs_inode_change_flags(), which does the read-modify-write under
inode->lock, uses it in compress_file_range(), and makes btrfs_fileattr_set()
apply only the bits it changed.  Patch 2 converts the two remaining runtime
writers (prop_compression_apply() and btrfs_prealloc_file_range()).

Reproducer: on a compress=zstd mount, toggle FS_XFLAG_NODUMP with
FS_IOC_FSSETXATTR while fsync()ing 256K of data that passes the compression
heuristic but does not compress.  On a 4 CPU arm64 VM (7.4-rc2 + KCSAN):

  unpatched: NOCOMPRESS lost in 630 of 3000 iterations (loop device)
             and in 422 of 2000 iterations (virtio disk)
  patched:   0 of 3000 and 0 of 2000

An fstests test based on the reproducer is posted separately to fstests@.

Karthick Kumaran (2):
  btrfs: fix lost inode flag updates between writeback and fileattr_set
  btrfs: serialize the remaining runtime updates of inode->flags

 fs/btrfs/btrfs_inode.h | 27 ++++++++++++++++++++++++++-
 fs/btrfs/inode.c       |  4 ++--
 fs/btrfs/ioctl.c       | 15 +++++++++++++--
 fs/btrfs/props.c       | 12 ++++++------
 4 files changed, 47 insertions(+), 11 deletions(-)

base-commit: 97d73c8251226cf27cc6656b4c542869bb8c69fa

Signed-off-by: Karthick Kumaran <karthickkumaran.asv@gmail.com>
---
Karthick Kumaran (2):
      btrfs: fix lost inode flag updates between writeback and fileattr_set
      btrfs: serialize the remaining runtime updates of inode->flags

 fs/btrfs/btrfs_inode.h | 27 ++++++++++++++++++++++++++-
 fs/btrfs/inode.c       |  4 ++--
 fs/btrfs/ioctl.c       | 15 +++++++++++++--
 fs/btrfs/props.c       | 12 ++++++------
 4 files changed, 47 insertions(+), 11 deletions(-)
---
base-commit: 4e4ea25ed9546eaed3c04dae97be577503af1ab8
change-id: 20261201-btrfs-inode-flags-race-406abffa734b

Best regards,
-- 
Karthick Kumaran <karthickkumaran.asv@gmail.com>

