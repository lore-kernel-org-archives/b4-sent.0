From: Ernest Borowski <ernest.borowski.git@proton.me>
Subject: [PATCH v8 0/9] ntfs: keep allocations under mrec_lock out of
 filesystem reclaim
Date: Thu, 31 Dec 2026 20:21:29 +0100
Message-Id: <20261231-ntfs-metadata-folio-nofs-v8-0-03cc4734122a@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/43R20oDMRAG4FeRXBvNcZN45XuIF5OTjdikbOJSK
 X13k4pQFyx7+Q+Tjz/MCdUwp1DR090JzWFJNZXcg76/Q24H+S3g5HtGjLCJMqJxbrHifWjgoQG
 O5SMVnEufERKpoVJyJSTqzw9ziOl4oV9ef3L9tO/BteGNDQs1YDtDdrsxGvLjhc/h2MbCLtVW5
 q9LuYUO6LeH+b/HQjHFxhgnuJ+Ed+r5MJdW8sM+oNFjYVcQozcghgl2oBkwJcFFvob4Voh3SFj
 QnmjndPBrSGyFRIe44UY5Yr3gcg3JrZDsUL9mAGetNRHW0HQNsRvQNL6mgpBaWg+RriG1FVIdU
 pZwwgLoSfyBzufzN7kiSD+pAgAA
X-Change-ID: 20261208-ntfs-metadata-folio-nofs-00f191553745
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, stable@vger.kernel.org, 
 Baolin Liu <liubaolin@kylinos.cn>, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=3166;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=sTc88ygzs7HIuWxAWzpYAEZoCOgtwxBlbnaQR/VJvzQ=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyz1VbL9SRXGeRU/BS37zjWzpCUvDGjLNWySqRGfvPpr
 t01U4Q7SlkYxLgYZMUUWTr+3wjxCfn2aVmcVh/MHFYmkCEMXJwCMBHOYob/KWdYjW61fH/OMCNj
 u9xE/vQz6U/mrY5oWLrdXTi26PfSWoZ/OmV5YsJimtmZT6Padpl0hZ5ftE4uLFV6qcfF7Tqhjxe
 zAgA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Reclaim takes the mrec_lock of an inode that it evicts with a dirty mft
record, so an allocation under an mrec_lock must not enter filesystem
reclaim. Patches 1 to 3 fix three paths that did: metadata folio reads,
attribute writes and readdir.

Patches 4 to 9 fix ntfs_readdir(). It skips names when the next entry
is deleted between two getdents64() calls, it can deadlock with
the eviction of a reparse point, and up to v7.4 with fsync() when
the user buffer maps a file in the same directory. It also reports
a directory as complete that it cannot read completely, or that has
an empty index block. A damaged index can keep it busy for hours.

The series applies to ntfs-next 2a9ce7ebcb9. The linux-ntfs tests [1]
show no regression.

[1] https://github.com/xerrni/linux-ntfs

---
Changes in v8:
- Rebased on 2a9ce7ebcb9. Since the 7.5 merge window, getdents64()
  no longer writes to the user buffer in dir_emit(). Patches 3 and 5 say
  what is left to fix there.
- Patch 1: add the Fixes tag and Cc stable.
- Patch 5: ask for a large buffer only when the names already read need
  one, so that a caller that stops early does not pay for it, and read
  only a little more when the caller's buffer is exactly full.
- Patch 7: readdir keeps -ENOMEM from the lookup of the index root too.
- Patch 9: multiply instead of dividing, which did not link on 32-bit,
  and take the index for no larger than the device either.
- Link to v7: https://patch.msgid.link/20261222-ntfs-metadata-folio-nofs-v7-0-7b0302ea8641@proton.me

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
      ntfs: do not hold mrec_lock while readdir returns names
      ntfs: return an error from readdir when the index cannot be read
      ntfs: keep the error when an index block cannot be read
      ntfs: do not end readdir at an empty index block
      ntfs: stop readdir in an index that is not a tree

 fs/ntfs/aops.c  |  44 ++++--
 fs/ntfs/dir.c   | 417 +++++++++++++++++++++++++++++++++++++++-----------------
 fs/ntfs/index.c | 139 ++++++++++---------
 fs/ntfs/index.h |   2 +-
 fs/ntfs/inode.c |  32 ++++-
 5 files changed, 430 insertions(+), 204 deletions(-)
---
base-commit: 2a9ce7ebcb946e3c168b6b8185fd0494234b8908
change-id: 20261208-ntfs-metadata-folio-nofs-00f191553745

Best regards,
--  
Ernest Borowski <ernest.borowski.git@proton.me>

