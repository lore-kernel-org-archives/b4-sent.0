From: Ernest Borowski <ernest.borowski.git@proton.me>
Subject: [PATCH v8 0/6] btrfs: fix truncates that fail at the qgroup limit
Date: Tue, 22 Dec 2026 01:25:45 +0100
Message-Id: <20261222-btrfs-truncate-qgroup-v8-0-a7a07963701b@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/43OwWrEIBQF0F8ZXNcSrSaxq/5H6cJnXiYWqunTh
 ClD/r06QyEMBLoRrtx3uFeWkDwm9nq6MsLVJx9DCf3TibnJhjNyP5TMZCNbIZuOQ6Yx8UxLcDY
 j/z5TXGbevwiB5VGDcqzczoSjv9zc9497Tgt8ossVqw2wCTmQDW6qX3d2jMQDXnItTD7lSD+3Z
 auq0N+I/mDEqnjD0QxGWMBOQv82U8wxPH8hqyNWvVOEPlJ0UUwjLWoJzhr5qLQ7RYojpS2KAjM
 oJYUYAR+V7l9KVxSNQmkDMJbuXtm27RcUYM68vwEAAA==
X-Change-ID: 20261207-btrfs-truncate-qgroup-8311e8314d4c
To: linux-btrfs@vger.kernel.org
Cc: David Sterba <dsterba@suse.com>, Chris Mason <mason@kernel.org>, 
 Qu Wenruo <wqu@suse.com>, Filipe Manana <fdmanana@suse.com>, 
 stable@vger.kernel.org, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=2579;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=FZgrI/RdAJ5685daTZsrA5FeAkRDDAXy+lLyA3Q+vGU=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmzNw52brhUGvMv94LJjjfUP285qJes7tZ7OBoeOPclaG
 Lzi412pjlIWBjEuBlkxRZaO/zdCfEK+fVoWp9UHM4eVCWQIAxenAExEMZiR4eHb7fNM7kbOFH84
 c/Hn7ZFcl0K8G2c3Ts/qDN5XtFBoYhXD/8hValO8FKV+fN1TOf+esnzAou3bpnSVPpA93/x4x+t
 WewYA
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A shrinking truncate that fails with -EDQUOT can leave file extent items
past the new size. A later write past EOF then over-counts nbytes, and
"btrfs check" reports "nbytes wrong". btrfs/232 failed 11 of 360 runs
because of it.

Patch 3 lets the truncate transactions use the global reserve, as unlink
does. Patches 1, 2 and 6 fix other steps that can still fail. Patches 4
and 5 handle a truncate that fails anyway: patch 4 drops the extents
it left past EOF when the file grows again, and patch 5 makes later
writes and fsyncs look for them.

In the fstests series, btrfs/368 tests patch 3 and btrfs/369 tests
patch 1. The other reproducers are in linux-ntfs [1],
tests/btrfs_truncate.sh.

[1] https://github.com/xerrni/linux-ntfs

---
Changes in v8:
- Patch 1: give the file its old size back only when no dirty data past
  the new size was dropped, since the old data on disk would show
  up in its place. Before dropping the folio at the new size, wait
  for one that a page pin dirtied. Do this for files without links too.
- Patch 4: when fallocate() grows the file, replace the part past EOF
  of an extent that crosses EOF, and check the inode update.
- New patch 5: appending to a file after a failed truncate could still
  give the wrong nbytes.
- New patch 6: the inode item kept the bytes of preallocated extents
  that a truncate deleted before it got to a compressed inline extent.
- Patches 2 and 3: no changes.
- Link to v7: https://patch.msgid.link/20261221-btrfs-truncate-qgroup-v7-0-5e1459bbf026@proton.me

---
Ernest Borowski (6):
      btrfs: keep the size when truncating a compressed inline extent fails
      btrfs: do not fail setattr at the qgroup limit after a size change
      btrfs: do not enforce qgroup limits on truncate transactions
      btrfs: drop extents left past EOF when a NO_HOLES file grows
      btrfs: remember when a failed truncate left extents past EOF
      btrfs: update the inode before truncating a compressed inline extent

 fs/btrfs/btrfs_inode.h      |  12 +++
 fs/btrfs/file.c             |  11 ++-
 fs/btrfs/free-space-cache.c |   2 +-
 fs/btrfs/inode-item.c       |   7 +-
 fs/btrfs/inode-item.h       |   6 +-
 fs/btrfs/inode.c            | 191 ++++++++++++++++++++++++++++++++++++--------
 fs/btrfs/tree-log.c         |   2 +-
 7 files changed, 192 insertions(+), 39 deletions(-)
---
base-commit: fbedd949320b4a18845522c7d594abe4f3c7e80f
change-id: 20261207-btrfs-truncate-qgroup-8311e8314d4c

Best regards,
--  
Ernest Borowski <ernest.borowski.git@proton.me>

