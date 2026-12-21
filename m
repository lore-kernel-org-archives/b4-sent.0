From: Ernest Borowski <ernest.borowski.git@proton.me>
Subject: [PATCH v3 0/5] ntfs: keep allocations under mrec_lock out of
 filesystem reclaim
Date: Mon, 21 Dec 2026 08:05:01 +0100
Message-Id: <20261221-ntfs-metadata-folio-nofs-v3-0-4ba8d08cc8ed@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/33OQQ7CIBAF0KsY1o4Cba248h7GxZQOFmPBADYa0
 7tbakzc6PL/zLz8J4sULEW2WzxZoMFG690UiuWC6Q7dicC2U2aSy42QfAsumQg9JWwxIRh/sR6
 cnzrOjVCiqoq6rNj0fg1k7H2mD8d3jrfmTDplL180GAmagE53ucryeuYd3VM+6GxMPjzmcYPI0
 GeH+r1jECBAKaXLot2Ura731+CTd6ueWN4xyC9Iij+QBA4atxJlXaE2xTc0juML4bbf/TwBAAA
 =
X-Change-ID: 20261208-ntfs-metadata-folio-nofs-00f191553745
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=3227;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=xR78/9aUtLiIm4bdjk2vTcvXKdhW6US45n0bKzPgEyw=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyN83PPO05svGC2u+PXK9ulQepy39MWFUkYLD7ux/vkJ
 JvjtTMzO0pZGMS4GGTFFFk6/t8I8Qn59mlZnFYfzBxWJpAhDFycAjCR0nRGhllJkf84tBRN78rd
 6LFdvqjt0CXrBTM5FTcvntCSr3dD8ATD/7oDG55d8Ardd/RDtF3/TZsp17/fKD3pyOy97vz+uWy
 uR9kA
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Reclaim takes an inode's mrec_lock when it evicts an inode whose mft
record is still dirty after a failed write. An allocation that can enter
filesystem reclaim while an mrec_lock is held takes the two
in the opposite order, which lockdep reports as a possible deadlock.
v1 (now patch 1) fixed the metadata folio reads. Baolin Liu found that
with v1 applied, &ni->mrec_lock still depended on fs_reclaim, and named
three candidate paths.

To find every such path, a debug hook in fs_reclaim_acquire() printed
each distinct stack that allocated with __GFP_FS while an mrec_lock
class was held, during the linux-ntfs reproducers [1] and a script
for readdir, create, xattrs, named streams and hard links. With
patch 1 alone it found two paths. Patch 2 fixes index block writes
in create and link, and patch 3 fixes readdir, one of Baolin's
candidates. With the series the hook found none, and after Baolin's
workload /proc/lockdep shows no mrec_lock class that depends
on fs_reclaim.

Patches 4 and 5 are new and fix two more bugs in ntfs_readdir(). Patch 4
is for names that go missing when another process deletes the next one
between two getdents64() calls. Patch 5 is for a deadlock that a nofs
scope cannot prevent. readdir copies the names to the user buffer
with the directory's mrec_lock held, so when that buffer is a mapping
of a file in the same directory, getdents64() and fsync() of the file
can hang.

Baolin's other two candidates do not allocate with __GFP_FS under
mrec_lock. ntfs_new_attr_flags() makes only an empty attribute
non-resident, which needs no folio, and ntfs_iget() allocates the inode
with GFP_NOFS and reads metadata through ntfs_read_metadata_folio().

The series applies to ntfs-next 2b1076d0909. On a lockdep kernel
the other linux-ntfs reproducers give the same results with it
as without it.

[1] https://github.com/xerrni/linux-ntfs

---
Changes in v3:
- New patches 4 and 5. The new test tests/ntfs_readdir_user_buffer.sh
  hangs without patch 5, and misses names without patch 4.
- Patches 2 and 3: added Fixes tags, no code changes.
- Patch 1: no changes.
- Link to v2: https://patch.msgid.link/20261221-ntfs-metadata-folio-nofs-v2-0-ca82a275acf3@proton.me

Changes in v2:
- Patch 1: no changes, rebased onto ntfs-next 2b1076d0909.
- New patches 2 and 3 for the remaining paths (Baolin Liu).
- Link to v1: https://patch.msgid.link/20261209-ntfs-metadata-folio-nofs-v1-1-999c43d64dc7@proton.me

---
Ernest Borowski (5):
      ntfs: keep metadata folio reads out of filesystem reclaim
      ntfs: keep attribute writes out of filesystem reclaim
      ntfs: keep readdir out of filesystem reclaim
      ntfs: do not end readdir early when the next entry was deleted
      ntfs: do not hold mrec_lock while readdir copies names to user space

 fs/ntfs/aops.c  |  44 +++++---
 fs/ntfs/dir.c   | 336 +++++++++++++++++++++++++++++++++++++-------------------
 fs/ntfs/inode.c |  32 +++++-
 3 files changed, 288 insertions(+), 124 deletions(-)
---
base-commit: 2b1076d090983d56320f6054f2b6c2141997429a
change-id: 20261208-ntfs-metadata-folio-nofs-00f191553745

Best regards,
--  
Ernest Borowski <ernest.borowski.git@proton.me>

