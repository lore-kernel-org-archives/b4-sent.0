From: Ernest Borowski <ernest.borowski.git@proton.me>
Subject: [PATCH v4 0/5] ntfs: keep allocations under mrec_lock out of
 filesystem reclaim
Date: Mon, 21 Dec 2026 09:13:56 +0100
Message-Id: <20261221-ntfs-metadata-folio-nofs-v4-0-39397c0bd435@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/43O3WoDIRAF4FcJXnda/zaruep7hFy4OnYtjQa1S
 0rYd69uKYRCSy/PYebj3EjBHLCQw+5GMi6hhBRbkA87YmcTXxCCa5lwyveMUwWx+gJnrMaZasC
 nt5AgptZR6plmwyBGOZD2fsnow3Wjj6evXN6nV7S1e/1iMgVhyibauVddftr4iNfaD+ZQasof2
 7iFdeh7h/59x8KAgdbaSuH20tnx+ZJTTfHxjKTvWPgdxNkfEAcK1ihu+DgY68VPSPwXEg2Sk1G
 OKmsVuntoXddPU43QyoUBAAA=
X-Change-ID: 20261208-ntfs-metadata-folio-nofs-00f191553745
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=2119;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=KPRTStt8yOikv7zJmqoUwLgv4mreHNtsLmK02uxyEOM=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyN+0d9eue2Pb/zz5JjtV/tfIcNuQs03cXKFygtP6Rzk
 CnpdrFLRykLgxgXg6yYIkvH/xshPiHfPi2L0+qDmcPKBDKEgYtTACYymZ+R4co75vOf9b2+WXvO
 +G+/kqkipvJ9cVQR2zev3JPX+Fj3STEy3FvwpsHvsbevY9i+isdLOi8aJWb7nl7YK7gidJLmRL1
 yDgA=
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

Please do not apply v3. Its patch 5 cuts large directories short
for callers such as ksmbd.

The series applies to ntfs-next 2b1076d0909. The linux-ntfs tests [1]
show no regression.

[1] https://github.com/xerrni/linux-ntfs

---
Changes in v4:
- Patch 5: read on until dir_emit() stops or the directory ends.
  In v3 a caller that calls iterate_dir() only once saw
  342 of 3002 names.
- Patch 5: copy only names that readdir shows, read ahead once per call,
  and look up the d_type of a reparse point without the mrec_lock.
- Patch 4: record the position of the entry that the lookup stopped at.
- Patches 1 to 3: no code changes.
- Shorter commit messages.
- Link to v3: https://patch.msgid.link/20261221-ntfs-metadata-folio-nofs-v3-0-4ba8d08cc8ed@proton.me

---
Ernest Borowski (5):
      ntfs: keep metadata folio reads out of filesystem reclaim
      ntfs: keep attribute writes out of filesystem reclaim
      ntfs: keep readdir out of filesystem reclaim
      ntfs: do not end readdir early when the next entry was deleted
      ntfs: do not hold mrec_lock while readdir copies names to user space

 fs/ntfs/aops.c  |  44 +++++--
 fs/ntfs/dir.c   | 374 +++++++++++++++++++++++++++++++++++---------------------
 fs/ntfs/index.c |   1 +
 fs/ntfs/inode.c |  32 ++++-
 4 files changed, 300 insertions(+), 151 deletions(-)
---
base-commit: 2b1076d090983d56320f6054f2b6c2141997429a
change-id: 20261208-ntfs-metadata-folio-nofs-00f191553745

Best regards,
--  
Ernest Borowski <ernest.borowski.git@proton.me>

