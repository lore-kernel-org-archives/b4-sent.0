From: Ernest Borowski <ernest.borowski.git@proton.me>
Subject: [PATCH v6 0/9] ntfs: keep allocations under mrec_lock out of
 filesystem reclaim
Date: Tue, 22 Dec 2026 13:59:11 +0100
Message-Id: <20261222-ntfs-metadata-folio-nofs-v6-0-47e4585bdaf1@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/43R20rEMBAG4FdZcm00x7bZK99DvJicbMRNliSWl
 aXvblIRloKyl/8w8/HDXFFxObiCjocrym4JJaTYwvBwQGaG+OZwsC0jRthAGZlwrL7gk6tgoQL
 26SMkHFObEeKpolLyUUjUzs/Z+XDZ6JfXn1w+9bsztXt9Q0NxWGeIZu6jLj9tfHSX2hfmUGrKX
 1u5hXbot4f6u8dCMcVKKSO4HYQ14/M5p5ri48mh3mNhNxCj/0AME2xgYsBGCcbzPcTvhXiDhIb
 JksmYydk9JO6FRIO44mo0RFvB5R6S90KyQe2bDozWWnm4hdZ1/QbwW+HmFwIAAA==
X-Change-ID: 20261208-ntfs-metadata-folio-nofs-00f191553745
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, Baolin Liu <liubaolin@kylinos.cn>, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=2685;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=4UhC8EGUwhPcsLa+bL4PNDvMH13JGU6e7h6BH9FvTWw=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmytEoWUeZau9q7JU/O1HC2+HjMTv3jusqUZW4vs/ke3V
 vg9c3zQUcrCIMbFICumyNLx/0aIT8i3T8vitPpg5rAygQxh4OIUgIlsn8fI0CbzZPczmyt8FyUq
 OJTSPe8u+X/t65/UbxLm39oLzly+b8Xw33/BoWPS6jtN3/eu+b33q/zfm9POb9iY8t9XPXLLHPd
 PBzkA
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
Changes in v6:
- Patch 5: continue after the last name returned instead of from
  the next one. v5 returned the same names of a damaged index on every
  call when the user buffer got full (Baolin), and lost names when
  the allocation of the key failed.
- Patch 5: copy the index entries as they are, so that ntfs_filldir()
  stays the same, and start with an 8 KiB buffer.
- Patch 4: end the listing of an unsorted index there, too.
- New patches 6 and 7: return errors from readdir.
- New patches 8 and 9: empty index blocks, and an index that
  is not a tree. New reproducer for 6 to 9: tests/ntfs_readdir_error.sh.
- Patches 1 to 3: add Baolin's Reviewed-by; one comment in 2.
- Link to v5: https://patch.msgid.link/20261221-ntfs-metadata-folio-nofs-v5-0-208eacbbb9fa@proton.me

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

 fs/ntfs/aops.c  |  44 +++++---
 fs/ntfs/dir.c   | 331 ++++++++++++++++++++++++++++++++++++++------------------
 fs/ntfs/index.c |  92 ++++++++--------
 fs/ntfs/index.h |   2 +-
 fs/ntfs/inode.c |  32 +++++-
 5 files changed, 336 insertions(+), 165 deletions(-)
---
base-commit: 2b1076d090983d56320f6054f2b6c2141997429a
change-id: 20261208-ntfs-metadata-folio-nofs-00f191553745

Best regards,
--  
Ernest Borowski <ernest.borowski.git@proton.me>

