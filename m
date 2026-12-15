From: Ernest Borowski <ernest.borowski.git@proton.me>
Subject: [PATCH v4 0/8] ntfs: compressed write fixes
Date: Tue, 15 Dec 2026 02:12:34 +0100
Message-Id: <20261215-b4-ntfs-compress-fix-v4-0-e1a889d07151@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/43Pz24CIRAG8FcxnIvl34LbU9/D9DDgbJcmggEkN
 mbfXVgvxtikx28YfvnmSjImj5l8bK4kYfXZx9CCetsQN0P4RuoPLRPBhOZccGoVDWXK1MXjKWH
 OdPIXKlBP3BipmDCkfW0vbbyy+697zmf7g650q29YyEhtguDmPurk++oGvJS+MPtcYvpdi1Xeo
 XsHwdnrDpVTRlEZp+3IYJSHz1OKJYbtEUnvUMUj8schVTRk2MGod0wNAOYZkf9BZEOsZSAHDaB
 RPCLLstwAhX5+2XUBAAA=
X-Change-ID: 20261121-b4-ntfs-compress-fix-2e6f17734027
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, stable@vger.kernel.org, 
 Ernest Borowski <ernest.borowski.git@proton.me>, 
 Baolin Liu <liubaolin@kylinos.cn>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=3994;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=vNaKpu6WjTrnzSXMcjUWvstAUBaI6Dw9y5cFWMhObGg=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyFKczRu3bqxTCGX3epqtpq65fDwhhyizFzvbnZPpZAJ
 +a9eWYdpSwMYlwMsmKKLB3/b4T4hHz7tCxOqw9mDisTyBAGLk4BmEjfPYb/Za+7OXNDQnoX5Pgm
 587UZT3ud8fq3qU3UicvbZqhvNLAgOF/wX3tU+LOkl4cz3k1XVMtAh4m7Dye/kr41pwv8nHbl61
 jAwA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Writing to a compressed file on a volume whose free space is fragmented
overwrites other files, directory index blocks and MFT records.
ntfs_write_cb() asks for one contiguous run, gets a shorter one, and
still writes the whole compression block there. Patch 1 fixes that, and
the other patches fix bugs found while testing it:

  1  allocate and write a compression block run by run
  2  allow creating files in a compressed directory
  3  read pages past the initialized size as zeroes, so an extending
     write does not fail with -EIO
  4  do not take other files' delalloc reservations, which makes their
     writeback fail with -ENOSPC
  5  keep the start of a compression block in a loff_t, so a partial
     write past 2 GiB does not lose the rest of the block (new in v4)
  6  hold mrec_lock while a compressed write updates the mapping pairs,
     so that a concurrent getxattr() does not use the freed attribute
     list (new in v4)
  7  keep the old compression block until the new one is in place
  8  restore the runlist when a hole punch cannot write the mapping
     pairs, so that the range does not read as zeroes

Each patch has a reproducer in https://github.com/xerrni/linux-ntfs
(tests/ntfs_compressed_*.sh and tests/ntfs_punch_hole_errors.sh), run
with KASAN, lockdep, UBSAN and fail-nth at every allocation site,
on 512 B and 4 KiB clusters (up to 64 KiB for hole punches). All fail
on ntfs-next and pass with this series, except one dmesg check. Reading
the files back in ntfs3 hits a double unlock in ntfs3's ntfs_readdir(),
fixed by [1] in vfs.fixes. The files read back intact in ntfs, ntfs-3g
and ntfs3, and ntfsck -n is clean.

This series and the delalloc series (v10 follows this mail) merge
without conflicts, but the result does not build. Patch 8 removes
ntfs_rl_punch_hole(), which patch 8 of the delalloc series calls. I will
rebase whichever lands second.

[1] https://lore.kernel.org/all/tencent_DEBEA5691557400C67C2D73D54FA91054305@qq.com/

---
Changes in v4:
- Rebased onto ntfs-next b327e561ac1e.
- Patch 1: each bio is submitted before the next one is allocated.
  v3 held one bio back for bio_chain() while it allocated the next,
  which block/bio.c forbids for bios from the same pool. The runs
  are still written in parallel, with a single wait for all of them.
- Patches 2, 3 and 4: no changes. Added Baolin Liu's tags, Reviewed-by
  on all three and Tested-by on 2 and 3.
- New patch 5: fix writes past 2 GiB. New reproducer:
  tests/ntfs_compressed_past_2g.sh.
- New patch 6: hold mrec_lock while a compressed write updates
  the mapping pairs. New reproducer:
  tests/ntfs_compressed_xattr_race.sh.
- Patch 7 (was 5): ntfs_attr_replace_clusters() runs under that
  mrec_lock and checks it with lockdep.
- Patch 8 (was 6): no changes.
- Link to v3: https://patch.msgid.link/20261211-b4-ntfs-compress-fix-v3-0-bb0a356aa6e2@proton.me

---
Ernest Borowski (8):
      ntfs: allocate and write a compression block run by run
      ntfs: allow index root resizes in compressed directories
      ntfs: read pages past the initialized size of a compressed file as zeroes
      ntfs: do not consume delalloc reservations for compressed writes
      ntfs: fix compressed writes past 2 GiB
      ntfs: hold mrec_lock while a compressed write updates the mapping pairs
      ntfs: keep the old compression block until the new one is in place
      ntfs: restore the runlist when a hole punch cannot be written

 fs/ntfs/attrib.c   | 149 +++++++++++++++++++++++---------
 fs/ntfs/attrib.h   |   2 +
 fs/ntfs/compress.c | 247 +++++++++++++++++++++++++++++++++++++----------------
 fs/ntfs/runlist.c  |  22 +++--
 fs/ntfs/runlist.h  |   6 +-
 5 files changed, 305 insertions(+), 121 deletions(-)
---
base-commit: b327e561ac1e6a63d6a718ea05534089d68a1534
change-id: 20261121-b4-ntfs-compress-fix-2e6f17734027

Best regards,
--  
Ernest Borowski <ernest.borowski.git@proton.me>

