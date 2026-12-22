From: Ernest Borowski <ernest.borowski.git@proton.me>
Subject: [PATCH v7 0/9] ntfs: keep allocations under mrec_lock out of
 filesystem reclaim
Date: Tue, 22 Dec 2026 17:37:16 +0100
Message-Id: <20261222-ntfs-metadata-folio-nofs-v7-0-7b0302ea8641@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/43R3WoDIRAF4FcJXtfW3921V32P0otRx8bSaFjtk
 hL23asphbDQkMszjB9H5kwKzhELed6dyYxLLDGnFsaHHXF7SO9Io2+ZCCYGLthEUw2FHrCChwo
 05M+YacptxljghmstR6VJe36cMcTThX59+83ly36gq93rGxYKUjtDcvs+6vLThU94qn1hH0vN8
 /el3MI79NfD/N9j4ZRTY4xT0g/Ku/HlOOea0+MBSe+xiCtI8BuQoIw6mASIUYMLcgvJeyHZIGV
 h8mxybkK/hdS9kGqQNNKMjlmvpN5C+l5IN6hdE8FZa02ALTRcQ+IGNPSvjaj0pK2HwK+hdV1/A
 Ax3khVgAgAA
X-Change-ID: 20261208-ntfs-metadata-folio-nofs-00f191553745
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, Baolin Liu <liubaolin@kylinos.cn>, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=2448;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=8IVHfyXxAAAskFN+RgdqB6VAg1ItuXIRsw8AOqmCAZk=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyt5bY6y7dfcnz4w3i+DouGwvOJwU8sVx+eojjtnuDlp
 a/vcrR+7ihlYRDjYpAVU2Tp+H8jxCfk26dlcVp9MHNYmUCGMHBxCsBEDn1i+Gf+lPXZ69c7828G
 XgzanSDVM4FHhWG926wP1y87v23/4tvKyDCLP4jb7lGjRrjIRMuZEx7p95y1Nz2xIijAwUb11JN
 OBm4A
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Reclaim takes the mrec_lock of an inode that it evicts with a dirty mft
record, so an allocation under an mrec_lock must not enter filesystem
reclaim. Patches 1 to 3 fix the paths that did: metadata folio reads,
attribute writes and readdir. With a check in fs_reclaim_acquire(),
the linux-ntfs tests [1] hit no other path.

Patches 4 to 9 fix ntfs_readdir(). It skips names when the next entry
is deleted between two getdents64() calls, it can deadlock with fsync()
when the user buffer maps a file in the same directory, and it reports
a directory as complete that it cannot read completely, or that has
an empty index block. A damaged index can keep it busy for hours.

The series applies to ntfs-next 2b1076d0909. The linux-ntfs tests [1]
show no regression.

[1] https://github.com/xerrni/linux-ntfs

---
Changes in v7:
- Patch 5: DOS, hidden and system names take no space in the buffer,
  which cost extra lookups, and the buffer grows only if the caller has
  room for more names.
- Patch 6: do not return an error about an entry that the caller has
  not reached.
- Patch 9: take the index for no larger than the volume, stop on a fatal
  signal, and return the error at the end of the walk instead of losing
  it when the names take more than one call.
- Link to v6: https://patch.msgid.link/20261222-ntfs-metadata-folio-nofs-v6-0-47e4585bdaf1@proton.me

---
Ernest Borowski (9):
      ntfs: keep metadata folio reads out of filesystem reclaim
      ntfs: keep attribute writes out of filesystem reclaim
      ntfs: keep readdir out of filesystem reclaim
      ntfs: do not end readdir early when the next entry was deleted
      ntfs: do not hold mrec_lock while readdir copies names to user space
      ntfs: return an error from readdir when the index cannot be read
      ntfs: keep the error when an index block cannot be read
      ntfs: do not end readdir at an empty index block
      ntfs: stop readdir in an index that is not a tree

 fs/ntfs/aops.c  |  44 ++++--
 fs/ntfs/dir.c   | 417 +++++++++++++++++++++++++++++++++++++++-----------------
 fs/ntfs/index.c |  92 ++++++-------
 fs/ntfs/index.h |   2 +-
 fs/ntfs/inode.c |  32 ++++-
 5 files changed, 403 insertions(+), 184 deletions(-)
---
base-commit: 2b1076d090983d56320f6054f2b6c2141997429a
change-id: 20261208-ntfs-metadata-folio-nofs-00f191553745

Best regards,
--  
Ernest Borowski <ernest.borowski.git@proton.me>

