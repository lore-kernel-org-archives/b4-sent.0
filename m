From: Ernest Borowski <ernest.borowski.git@proton.me>
Subject: [PATCH v2 0/3] ntfs: keep allocations under mrec_lock out of
 filesystem reclaim
Date: Mon, 21 Dec 2026 01:09:44 +0100
Message-Id: <20261221-ntfs-metadata-folio-nofs-v2-0-ca82a275acf3@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WOTQ7CIBhEr9KwFgX6J668h+mCwofFWGgAm5qmd
 xdqXLp8k5mXWVEAbyCgS7EiD7MJxtkE7FAgOQh7B2xUYsQIaygjZ2yjDniEKJSIAmv3NA5blzJ
 CNOW0rsu2qlGaTx60WXb1rftyePUPkDH7cqMXAXDvhZVDjrL5tOstLDEXBhOi8+/93Eyz6PeD/
 /8xU0wx51xWpWoqJdvr5F109jgC6rZt+wAWK4o58wAAAA==
X-Change-ID: 20261208-ntfs-metadata-folio-nofs-00f191553745
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=2318;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=m4rrJIiGTasfo+n6F4tE9deyJ0DsbjNiO3dE0JKHoMQ=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyNPM+p97VOKh+eOX+9+YVXvZFCqtNjZjAzKmp22SV/f
 8h0NlW+o5SFQYyLQVZMkaXj/40Qn5Bvn5bFafXBzGFlAhnCwMUpABPR+sDw39u5+HZKUGlZotat
 mGVtYXd8Zzf/ZVvJslJSYF9n1orTNxn+Ch3J+zsxZ5qLV8+9zwaN8wpfFFc/5FmtbuxzJDBgr/o
 dZgA=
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

Baolin's other two candidates do not allocate with __GFP_FS under
mrec_lock. ntfs_new_attr_flags() makes only an empty attribute
non-resident, which needs no folio, and ntfs_iget() allocates the inode
with GFP_NOFS and reads metadata through ntfs_read_metadata_folio().

The series applies to ntfs-next 2b1076d0909. On a lockdep kernel
the linux-ntfs reproducers give the same results with it as without it.

[1] https://github.com/xerrni/linux-ntfs

---
Changes in v2:
- Patch 1: no changes, rebased onto ntfs-next 2b1076d0909.
- New patches 2 and 3 for the remaining paths (Baolin Liu).
- Link to v1: https://patch.msgid.link/20261209-ntfs-metadata-folio-nofs-v1-1-999c43d64dc7@proton.me

---
Ernest Borowski (3):
      ntfs: keep metadata folio reads out of filesystem reclaim
      ntfs: keep attribute writes out of filesystem reclaim
      ntfs: keep readdir out of filesystem reclaim

 fs/ntfs/aops.c  | 44 +++++++++++++++++++++++++++++++-------------
 fs/ntfs/dir.c   | 12 ++++++++++++
 fs/ntfs/inode.c | 32 +++++++++++++++++++++++++++++++-
 3 files changed, 74 insertions(+), 14 deletions(-)
---
base-commit: 2b1076d090983d56320f6054f2b6c2141997429a
change-id: 20261208-ntfs-metadata-folio-nofs-00f191553745

Best regards,
--  
Ernest Borowski <ernest.borowski.git@proton.me>

