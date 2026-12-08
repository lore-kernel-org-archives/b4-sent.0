From: Ernest Borowski <ernest.borowski.git@proton.me>
Subject: [PATCH v4 0/3] btrfs: fix truncates that fail at the qgroup limit
Date: Tue, 08 Dec 2026 02:27:47 +0100
Message-Id: <20261208-btrfs-truncate-qgroup-v4-0-e9d91abe72b8@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMwQrDIBBEfyXsuQsxlbb0V0oPatbEHjTd1RAI+
 fdqcxl4w8zbQYgDCTy7HZjWICHFCvrSgZtNnAjDWBmGfripob+jzewFM5foTCb8TpzKgo+rUlR
 Dj9pB/S5MPmx/7+t9shT7IZebrC2sEULLJrq5VafWJ8ZIW4bj+AEJg0uTmgAAAA==
X-Change-ID: 20261207-btrfs-truncate-qgroup-8311e8314d4c
To: linux-btrfs@vger.kernel.org
Cc: David Sterba <dsterba@suse.com>, Chris Mason <mason@kernel.org>, 
 Qu Wenruo <wqu@suse.com>, Filipe Manana <fdmanana@suse.com>, 
 stable@vger.kernel.org, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=2656;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=hBNVhn7BBN/d+PNJOfswrRcxYFSimw52fA3ynsO39WA=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmzxWJFlRvqc0U1nqz4UV816W69YF/rO90t73jeJj9vk/
 +vlCup2lLIwiHExyIopsnT8vxHiE/Lt07I4rT6YOaxMIEMYuDgFYCInZjAynHJvnPU/JH2O1Pu3
 L1N+yu35eydj6o6fUWfDF7UJFCzfF8/wT1PvTph6csL7DPUPl1JZVK/w7Vt/65+PhKq3X/qBQmU
 NfgA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A shrinking truncate at the qgroup limit can fail with -EDQUOT after
the ordered extents it waited for have lowered disk_i_size.  The file
extent items past the new size then stay, a later write past EOF
over-counts nbytes, and "btrfs check" reports "nbytes wrong".
btrfs/232 failed 11 of 360 runs because of it.

Patch 3 lets the truncate transactions fall back to the global reserve,
as unlink does. With patch 3, two other steps of a truncate at the
limit can still fail with -EDQUOT, and the first two patches handle
them. btrfs_truncate_block() can fail on a compressed inline extent,
and the file then keeps the new size with the old data past it. Patch
1 keeps the old size instead. The inode update in btrfs_setattr() after
the size change can fail too. The truncate then returns an error
although it has completed, and the setuid and setgid bits are cleared
only in memory. Patch 2 lets that update use the global reserve as
well. It also skips the ACL update after a truncate. That update can
fail in the same way, and it is not needed, because the ACL does not
hold the setuid and setgid bits.

Patch 3 was patch 2 of v3 of "btrfs: fix two nbytes over-counts, do not
split COW direct writes".  The three patches of that series fix
unrelated bugs, so v4 sends them as separate submissions.

The fstests series sent after this one adds btrfs/368 for patch 3 and
btrfs/369 for patch 1.

---
Changes in v4:
- New patch 1: keep the old size when truncating a compressed inline
  extent fails.  With patch 3 applied, a truncate at the qgroup limit
  can hit that bug.
- New patch 2: do not fail the inode update in btrfs_setattr() at the
  qgroup limit after a size change, and skip the ACL update after a
  truncate.  With patch 3 applied, a truncate at the limit could return
  -EDQUOT after it had completed.
- Sent apart from the other two patches of v3.
- Rebased onto for-next c1cd84c09d57.
- Link to v3: https://patch.msgid.link/20261206-btrfs-cow-dio-extent-split-v3-2-cb9e447989c9@proton.me

---
Ernest Borowski (3):
      btrfs: keep the size when truncating a compressed inline extent fails
      btrfs: do not fail setattr at the qgroup limit after a size change
      btrfs: do not enforce qgroup limits on truncate transactions

 fs/btrfs/inode-item.c | 11 +++++++++--
 fs/btrfs/inode.c      | 53 +++++++++++++++++++++++++++++++++++++++++----------
 2 files changed, 52 insertions(+), 12 deletions(-)
---
base-commit: c1cd84c09d572ac1c202d1b196c48bc7b1b5ca9f
change-id: 20261207-btrfs-truncate-qgroup-8311e8314d4c

Best regards,
--  
Ernest Borowski <ernest.borowski.git@proton.me>

