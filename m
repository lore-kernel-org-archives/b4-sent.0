From: Ernest Borowski <ernest.borowski.git@proton.me>
Subject: [PATCH v9 0/5] btrfs: fix truncates that fail at the qgroup limit
Date: Thu, 31 Dec 2026 22:49:23 +0100
Message-Id: <20261231-btrfs-truncate-qgroup-v9-0-24654387af75@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/43OwWrEIBQF0F8ZXNeijsY4q/5H6cJnXiYWGlM1Y
 cqQf6/OUAiBQDfClfsO904SRo+JXE53EnHxyYexBPNyIm6w4xWp70omgomGC6Yp5NgnmuM8Opu
 Rfl9jmCfanjnH8shOOlJup4i9vz3c949nTjN8ossVqw2wCSlEO7qhfj3ZPkQ64i3XwuBTDvHns
 WyRFfob0R6MWCRlFE1nuAXUAtq3KYYcxtcvJHXEojYKV0eKKophwqIS4KwRe6XZKIIfKU1RJJh
 OSsF5D7hX9L8UXRSFXCoD0JfuXmm3ijhS2qJYbZk2zVkzDltlXddf9PIctAUCAAA=
X-Change-ID: 20261207-btrfs-truncate-qgroup-8311e8314d4c
To: linux-btrfs@vger.kernel.org
Cc: David Sterba <dsterba@suse.com>, Chris Mason <mason@kernel.org>, 
 Qu Wenruo <wqu@suse.com>, Filipe Manana <fdmanana@suse.com>, 
 stable@vger.kernel.org, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=2391;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=1LckO+c/e9aj5Ovit7NVtCM/+V9LUVkYHXIDSoMNGDA=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyzs483L3k6/03eJdNViecuHla+a+/Wdzz62Z/fDVnTW
 wXqs4Mmd5SyMIhxMciKKbJ0/L8R4hPy7dOyOK0+mDmsTCBDGLg4BWAinjsYGWYHHljwolBWteqF
 9bs9HmxLvu86+Uzw1qy+a4ESpV5bvNYxMtwSYbm+YuPSWzPb5We/tzuQFmKqlOQ1IyggxjzDv5D
 pAjMA
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A shrinking truncate that fails with -EDQUOT can leave file extent items
past the new size. A later write past EOF then over-counts nbytes, and
"btrfs check" reports "nbytes wrong". btrfs/232 failed 11 of 360 runs
because of it.

Patches 1 to 3 let a truncate work at the qgroup limit. Patch 5 handles
a truncate that fails for another reason. The extents left past EOF
are dropped before the file grows or is logged, or when it is closed.
Patch 4 fixes a lock that patch 5 depends on.

In the fstests series, btrfs/368 tests patch 3 and btrfs/369 tests
patch 1. The other reproducers are in linux-ntfs [1],
tests/btrfs_truncate.sh.

[1] https://github.com/xerrni/linux-ntfs

---
Changes in v9:
- Patch 1: rewritten. The truncate no longer fails when the inline
  extent can't be written again, so there is no size to give back. This
  replaces patch 6 of v8 too.
- Patch 2: Cc stable, no code changes.
- Patch 3: one transaction start less, because of patch 1.
- New patch 4: a direct write could expand the file with the inode lock
  only shared.
- New patch 5, in place of patches 4 and 5 of v8: a failed truncate
  keeps the new size and is finished later. Nothing has to look
  for extents past EOF any more.
- Link to v8: https://patch.msgid.link/20261222-btrfs-truncate-qgroup-v8-0-a7a07963701b@proton.me

---
Ernest Borowski (5):
      btrfs: do not fail a truncate that can't rewrite an inline extent
      btrfs: do not fail setattr at the qgroup limit after a size change
      btrfs: do not enforce qgroup limits on truncate transactions
      btrfs: lock the inode exclusively before a direct write expands it
      btrfs: finish a failed truncate before its extents are used again

 fs/btrfs/btrfs_inode.h |   7 ++
 fs/btrfs/direct-io.c   |  12 +--
 fs/btrfs/file-item.c   |  59 +++++++++++----
 fs/btrfs/file-item.h   |   1 +
 fs/btrfs/file.c        |  50 ++++++++++++-
 fs/btrfs/inode.c       | 198 +++++++++++++++++++++++++++++++++++--------------
 fs/btrfs/reflink.c     |  17 ++++-
 fs/btrfs/send.c        |   6 ++
 fs/btrfs/tree-log.c    |   8 +-
 fs/btrfs/verity.c      |   5 ++
 10 files changed, 278 insertions(+), 85 deletions(-)
---
base-commit: 1dde469a00192a3331d783f5101a427a7add71b2
change-id: 20261207-btrfs-truncate-qgroup-8311e8314d4c

Best regards,
--  
Ernest Borowski <ernest.borowski.git@proton.me>

