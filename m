From: Ernest Borowski <ernest.borowski.git@proton.me>
Subject: [PATCH v7 00/14] ntfs: compressed write fixes
Date: Tue, 22 Dec 2026 13:59:17 +0100
Message-Id: <20261222-b4-ntfs-compress-fix-v7-0-f530d07951cd@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/43RS27DIBAG4KtErEvL+9FV71F1AXjcUCk4Aheli
 nz3grOxrFrqcobh0z+aOyqQIxT0erqjDDWWOKVW6KcTCmeXPgHHodWIEaYoZRR7gdM8FhymyzV
 DKXiMN8xAjVRrLgjTqH1tL629su8fj7p8+y8Ic7f6hHcFsM8uhXNvdfJldRPc5j5wjmWe8s8ar
 NIOPTIwSv7OUCkmGIQOylviLB/ernmap/R8AdQzVLZFDhaprCHSOKsMEdI5vUf4fxDeEO+J41I
 5p4DtEbFF5AEi+jrUGWMHoqmke0RukKO7VNnXoXoYrZZa0LBH1BZhB4hqCOeWgDSCm8FskWVZf
 gHG1YJpRAIAAA==
X-Change-ID: 20261121-b4-ntfs-compress-fix-2e6f17734027
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, stable@vger.kernel.org, 
 Ernest Borowski <ernest.borowski.git@proton.me>, 
 Baolin Liu <liubaolin@kylinos.cn>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=3784;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=SNlcrV+pKhADMKYArjBTEGTbSumNwibmzHPLCk5Vctc=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmytErXdze/Oc565/rtlTtfzgOWTVl9nbOI5bXirrUt7R
 oR30O+yjlIWBjEuBlkxRZaO/zdCfEK+fVoWp9UHM4eVCWQIAxenAExEi5Phr8R3yV0MoYp3t7Vx
 PNu49vDPBX4KWgu5ZZXuyFy1Evbt1mRkmPHzlyvnGc83v/auSFaZnO5R5BZ5P0zz0ZppewUzzEO
 iuAE=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Writing to a compressed file on a volume whose free space is fragmented
overwrites other files, directory index blocks and MFT records.
ntfs_write_cb() asks for one contiguous run, gets a shorter one, and
still writes the whole compression block there. Patch 2 fixes that, and
the other patches fix bugs found while testing it.

The reproducers are in https://github.com/xerrni/linux-ntfs
(tests/*compressed_*.sh and tests/ntfs_punch_hole_errors.sh). Three
of them need patches of others: ntfs_compressed_reread needs
patch 1 of Baolin Liu's large folio series [3],
ntfs_compressed_short_runlist needs [2], and ntfs_compressed_frag_write
mounts ntfs3, which has a double unlock [1]. The series applies
to ntfs-next 2b1076d0909.

Patch 10 of v6 is gone. Richard Varone sent a fix for the same bug
before me [2]. His patch should go in first: without it, a compressed
write to a damaged file can still leave a run of negative length.

This series conflicts with the delalloc series
in ntfs_non_resident_attr_punch_hole(). That one also replaces
ntfs_available_clusters_count(), which patch 3 calls. I will rebase
whichever lands second.

[1] https://lore.kernel.org/all/tencent_DEBEA5691557400C67C2D73D54FA91054305@qq.com/
[2] https://lore.kernel.org/all/20261222114623.154272-1-rich.varone271@gmail.com/
[3] https://lore.kernel.org/all/20261221100654.1774911-1-baolin.liu@linux.dev/

---
Changes in v7:
- Drop patch 10 in favour of Richard Varone's [2].
- Patch 1 (was 4) and patch 3 (was 11): move the reservation fixes next
  to patch 2 (was 1), which made one of them worse.
- Patch 2: flush the vmap of the data before the bios take its pages.
- Patch 3: release the reservation under the lock.
- Patches 9 and 10 (were 7 and 8): return EIO for a damaged runlist.
- Patch 9: change a copy of the runlist, which needs no new variant
  of ntfs_rl_punch_hole().
- New patch 11: a write of a whole compression block whose source goes
  away during the copy no longer stores uninitialized pages.
- New patch 12: a write that fails midway returns what it wrote.
- New patch 13: zero the range before a write past the initialized size.
- New patch 14: no 4 GiB of allocated size for a small file.
- Link to v6: https://patch.msgid.link/20261222-b4-ntfs-compress-fix-v6-0-3390e58438d8@proton.me

---
Ernest Borowski (14):
      ntfs: do not consume delalloc reservations for compressed writes
      ntfs: allocate and write a compression block run by run
      ntfs: reserve the clusters of a compression block before allocating
      ntfs: allow index root resizes in compressed directories
      ntfs: read pages past the initialized size of a compressed file as zeroes
      ntfs: fix compressed writes past 2 GiB
      ntfs: hold mrec_lock while a compressed write updates the mapping pairs
      ntfs: do not compress a file that has clusters allocated
      ntfs: keep the old compression block until the new one is in place
      ntfs: restore the runlist when a hole punch cannot be written
      ntfs: do not write uninitialized pages after a short copy
      ntfs: return a short count when a compressed write fails midway
      ntfs: zero what a compressed write leaves before it
      ntfs: do not give a small compressed file 4 GiB of allocated size

 fs/ntfs/attrib.c   | 150 ++++++++++++++++-------
 fs/ntfs/attrib.h   |   2 +
 fs/ntfs/compress.c | 344 ++++++++++++++++++++++++++++++++++++++++-------------
 fs/ntfs/ea.c       |   9 ++
 fs/ntfs/file.c     |  17 ++-
 5 files changed, 395 insertions(+), 127 deletions(-)
---
base-commit: 2b1076d090983d56320f6054f2b6c2141997429a
change-id: 20261121-b4-ntfs-compress-fix-2e6f17734027

Best regards,
--  
Ernest Borowski <ernest.borowski.git@proton.me>

