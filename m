From: Ernest Borowski <ernest.borowski.git@proton.me>
Subject: [PATCH v5 0/5] ntfs: keep allocations under mrec_lock out of
 filesystem reclaim
Date: Mon, 21 Dec 2026 20:51:46 +0100
Message-Id: <20261221-ntfs-metadata-folio-nofs-v5-0-208eacbbb9fa@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/43OzUoDMRQF4FcpWRvNbyfpyvcQF/m5cSI2KUkcK
 mXe3WREKAWly3O49+NcUIUSoaLD7oIKLLHGnHqQDzvkZpPeAEffM2KE7SkjCqcWKj5CM940g0P
 +iBmn3DtCAtVUSj4Jifr7qUCI541+ef3J9dO+g2vDGxfWVMC2mOTmUQ35aeMTnNs4mGNtuXxt4
 xY6oN8d+u8dC8UUa62d4H4vvJueTyW3nB6PgMaOhV1BjP4DMUywM4oZNknjAr+F+L0Q75CwRnm
 inFPgbyFxLyQ6xDXXkyPWCy6voXVdvwHz4A/ozgEAAA==
X-Change-ID: 20261208-ntfs-metadata-folio-nofs-00f191553745
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=2036;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=NVIOv/UQ2tAogcOC1CFJuM+GaYR9wSO+I6X3kdeRHDY=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmzN5uDodWw/2608tt+fc9qpk3PzKeXLTpcTPHmC91nYh
 +1+tzSso5SFQYyLQVZMkaXj/40Qn5Bvn5bFafXBzGFlAhnCwMUpABM58ZnhDyeD65lnr6UY/fcm
 H23cdlxlv7vgId+f/jdtHWPT8j5NnsLwT0/0akCAWcvDGfM/Jd4T3PLcPmPBvV85c8VTXH9N8rY
 8wgEA
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Reclaim takes the mrec_lock of an inode that it evicts with a dirty mft
record, so an allocation under an mrec_lock must not enter filesystem
reclaim. Patches 1 to 3 fix the paths that did: metadata folio reads,
attribute writes and readdir. A debug hook in fs_reclaim_acquire() finds
no other path with the series applied.

Patches 4 and 5 fix two more bugs in ntfs_readdir(). It skips names when
the next entry is deleted between two getdents64() calls, and it can
deadlock with fsync() when the user buffer is a mapping of a file
in the same directory.

The series applies to ntfs-next 2b1076d0909. The linux-ntfs tests [1]
show no regression.

[1] https://github.com/xerrni/linux-ntfs

---
Changes in v5:
- Patch 5: end the listing when a damaged index is not sorted. In v4 one
  getdents64() call could return the same names again and again.
- Patch 5: read only 8 KiB of names first for callers that do not say
  how much they read, such as nfsd, and do not read on when the user
  buffer is exactly full.
- Patch 5: copy the header of the key and its name separately,
  for FORTIFY_SOURCE with clang.
- Patches 1 to 4: no changes.
- Link to v4: https://patch.msgid.link/20261221-ntfs-metadata-folio-nofs-v4-0-39397c0bd435@proton.me

---
Ernest Borowski (5):
      ntfs: keep metadata folio reads out of filesystem reclaim
      ntfs: keep attribute writes out of filesystem reclaim
      ntfs: keep readdir out of filesystem reclaim
      ntfs: do not end readdir early when the next entry was deleted
      ntfs: do not hold mrec_lock while readdir copies names to user space

 fs/ntfs/aops.c  |  44 +++++--
 fs/ntfs/dir.c   | 399 +++++++++++++++++++++++++++++++++++++-------------------
 fs/ntfs/index.c |   1 +
 fs/ntfs/inode.c |  32 ++++-
 4 files changed, 325 insertions(+), 151 deletions(-)
---
base-commit: 2b1076d090983d56320f6054f2b6c2141997429a
change-id: 20261208-ntfs-metadata-folio-nofs-00f191553745

Best regards,
--  
Ernest Borowski <ernest.borowski.git@proton.me>

