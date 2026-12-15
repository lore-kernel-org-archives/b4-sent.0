From: Ernest Borowski <ernest.borowski.git@proton.me>
Subject: [PATCH v5 0/3] btrfs: fix truncates that fail at the qgroup limit
Date: Tue, 15 Dec 2026 02:14:10 +0100
Message-Id: <20261215-btrfs-truncate-qgroup-v5-0-902ae52bca92@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WOQQ6CMBBFr0K6dgzUKujKexgWbRmgJrY4LQRDu
 LstxKWbSd7k/5e/MI9k0LNbtjDCyXjjbITzIWO6l7ZDME1kxnN+KXheggrUegg0Wi0DwrsjNw5
 QnYoC4xGN0Cx2B8LWzJv3Ue/sR/VEHZIsJZT0CIqk1X167drWEVicQwr0xgdHn23ZJJLoN6L6M
 2ISkANem2shFZZcVfeBXHD2+EJWr+v6BZFye8XtAAAA
X-Change-ID: 20261207-btrfs-truncate-qgroup-8311e8314d4c
To: linux-btrfs@vger.kernel.org
Cc: David Sterba <dsterba@suse.com>, Chris Mason <mason@kernel.org>, 
 Qu Wenruo <wqu@suse.com>, Filipe Manana <fdmanana@suse.com>, 
 stable@vger.kernel.org, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=2603;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=VrmYPrJImJaL6sMvFUljL+7eCCLGoawxlqY7vQMVNU0=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyFKUlvSvJqLdexVsy+q+F5oWnRVasJB1colU/JtNyuM
 GcrI2tcRykLgxgXg6yYIkvH/xshPiHfPi2L0+qDmcPKBDKEgYtTACbycTnD/+zenUx7+nw//dCP
 fLFJP1ST41KWRoDyst2qM2OL/yttu8vIsMJvzrqCzcezeqzMEwot907o3HKr6JzyUu1gZ1Pr42m
 8vAA=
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
Patch 1 keeps the old size when btrfs_truncate_block() fails
on a compressed inline extent, instead of leaving the new size with
the old data past it. Patch 2 lets the inode update in btrfs_setattr()
use the global reserve too, so a finished truncate no longer returns
an error with the cleared setuid and setgid bits only in memory. It also
skips the ACL update after a truncate, because the ACL does not hold
the setuid and setgid bits.

Patch 3 was patch 2 of v3 of "btrfs: fix two nbytes over-counts,
do not split COW direct writes". btrfs/368 and btrfs/369 in the fstests
series test patches 3 and 1.

---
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

 fs/btrfs/inode-item.c | 18 ++++++++++++++++--
 fs/btrfs/inode.c      | 52 +++++++++++++++++++++++++++++++++++++++++----------
 2 files changed, 58 insertions(+), 12 deletions(-)
---
base-commit: 0ec72da5582f941cb82430f4e63ba89488104994
change-id: 20261207-btrfs-truncate-qgroup-8311e8314d4c

Best regards,
--  
Ernest Borowski <ernest.borowski.git@proton.me>

