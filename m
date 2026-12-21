From: Ernest Borowski <ernest.borowski.git@proton.me>
Subject: [PATCH v6 0/3] btrfs: fix truncates that fail at the qgroup limit
Date: Mon, 21 Dec 2026 08:06:30 +0100
Message-Id: <20261221-btrfs-truncate-qgroup-v6-0-4b9d44211fbe@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3XOwQ6CMAwG4FcxO1vDJgh48j2Mh20UmIkbdoNgC
 O/uJjHx4qXJ37Rf/oV5JIOenXcLI5yMN87GcNrvmO6l7RBMEzMTmThxkZWgArUeAo1Wy4Dw7Mi
 NA1RHzjGOvMk1i78DYWvmj3u9bdmP6o46JCxdKOkRFEmr+7Ta2NYRWJxDOuiND45en2ZTnqBvi
 epPiSmHDLBuai4VlkJVl4FccPbwQJZKTMWPwot/ShGVOhMSC6G0rMWvsq7rG0/s590zAQAA
X-Change-ID: 20261207-btrfs-truncate-qgroup-8311e8314d4c
To: linux-btrfs@vger.kernel.org
Cc: David Sterba <dsterba@suse.com>, Chris Mason <mason@kernel.org>, 
 Qu Wenruo <wqu@suse.com>, Filipe Manana <fdmanana@suse.com>, 
 stable@vger.kernel.org, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=3568;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=pqpzgat0Who6myieVPgYELwaevWybFJF64GO6QbUFec=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyN89/ibWU+s4uFvvzjM9lmibCS2V7+WW075nks+fP6n
 /f/pqK2jlIWBjEuBlkxRZaO/zdCfEK+fVoWp9UHM4eVCWQIAxenAEzEawfD/4K5y2bw9GWfUf//
 7MDaebl3d/v2/ZM33tgj0LzFsFWSdQ7D//isjGeMftF89c07Fzyf4ZsomWNyUk9+c22LVHnFL5F
 6VgA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A shrinking truncate at the qgroup limit can fail with -EDQUOT after
the ordered extents it waited for have lowered disk_i_size. The file
extent items past the new size then stay, a later write past EOF
over-counts nbytes, and "btrfs check" reports "nbytes wrong". btrfs/232
failed 11 of 360 runs because of it.

Patch 3 lets the truncate transactions use the global reserve, as unlink
does. Two other steps of the truncate can then still fail with -EDQUOT.
Patch 1 keeps the old size and the data when btrfs_truncate_block()
fails on a compressed inline extent, instead of leaving the new size
with the old data past it. Patch 2 lets the inode update in btrfs_setattr()
use the global reserve too, so a finished truncate no longer returns
an error with the cleared setuid and setgid bits only in memory. It also
skips the ACL update after a truncate, because the ACL does not hold
the setuid and setgid bits.

Patch 3 was patch 2 of v3 of "btrfs: fix two nbytes over-counts,
do not split COW direct writes". btrfs/368 and btrfs/369 in the fstests
series test patches 3 and 1.

---
Changes in v6:
- Patch 1: rewritten. v5 restored the old size but left the zeroes
  of the new EOF folio in the page cache. The data past the new size
  read as zeroes, and the next write to the folio made that permanent.
  Drop the folio when the truncate fails, with writes through mmap
  locked out.
- Patch 1: do not touch the size when no extent was deleted, whatever
  the error, and never make it larger than it was. In v5 a deleted
  extent preallocated past EOF did that (a 4096-byte file became
  8192 bytes), and a file whose size was past the block of the inline
  extent lost the hole after it.
- Patches 2 and 3: no changes, apart from the context in patch 3.
- btrfs/369 in the fstests series now checks the data too.
- Rebased onto for-next fbedd949320.
- Link to v5: https://patch.msgid.link/20261215-btrfs-truncate-qgroup-v5-0-902ae52bca92@proton.me

Changes in v5:
- Patch 1: when the truncate fails, restore the old disk_i_size instead
  of the end of the inline extent. The extent can hold more bytes than
  the file after an earlier truncate, if the system crashed before
  the zeroed block was written. In v4 the next truncate that failed then
  made the file larger. With a 3000-byte file cut to 2000 bytes before
  such a crash, 5 of 49 truncates to 1000 bytes hit the limit and left
  a size of 3000 in v4, and 2000 in v5.
- Patch 2: also use the global reserve and skip the ACL update after
  a truncate to the same size. Such a truncate drops the blocks
  preallocated past EOF, and v4 still returned -EDQUOT after that
  for a setuid file with an access ACL.
- Patch 3: no changes.
- Rebased onto for-next 0ec72da5582f.
- Link to v4: https://patch.msgid.link/20261208-btrfs-truncate-qgroup-v4-0-e9d91abe72b8@proton.me

---
Ernest Borowski (3):
      btrfs: keep the size when truncating a compressed inline extent fails
      btrfs: do not fail setattr at the qgroup limit after a size change
      btrfs: do not enforce qgroup limits on truncate transactions

 fs/btrfs/free-space-cache.c |  2 +-
 fs/btrfs/inode-item.c       |  2 +-
 fs/btrfs/inode-item.h       |  5 ++-
 fs/btrfs/inode.c            | 96 +++++++++++++++++++++++++++++++++++++--------
 4 files changed, 85 insertions(+), 20 deletions(-)
---
base-commit: fbedd949320b4a18845522c7d594abe4f3c7e80f
change-id: 20261207-btrfs-truncate-qgroup-8311e8314d4c

Best regards,
--  
Ernest Borowski <ernest.borowski.git@proton.me>

