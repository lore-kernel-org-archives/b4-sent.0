From: Ernest Borowski <ernest.borowski.git@proton.me>
Subject: [PATCH v8 00/16] ntfs: compressed write fixes
Date: Tue, 22 Dec 2026 17:37:26 +0100
Message-Id: <20261222-b4-ntfs-compress-fix-v8-0-5d8186590318@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/43RzU7DMAwH8FeZciYQ5zuceA/EIUldWqSlU1Oqo
 anvTtJdSkWlHe04P/kv30jGscdMXk83MuLc535IpbBPJxI7nz6R9k2pCWdcA3CgQdI0tZnG4Xw
 ZMWfa9lfKUbdgjJCMG1K+lpfSXtn3j3udv8MXxqladSL4jDSMPsWutir5sroJr1Md6Po8DePPu
 tgMFbrvwIH9v8MMlFGUJurgmHeiebuMwzSk5zOSusPMt8hBkJkXRFnvtGVSeW/2iHgEEQUJgXm
 htPca+R6RW0QdILLGAW+ta5gBBXtEbZCju8yqxgHTtM4oIyHuEb1F+AGiCyKEY6isFLaxe8Q8g
 piCtEqwEsYpiH+usyzLL1NyufaJAgAA
X-Change-ID: 20261121-b4-ntfs-compress-fix-2e6f17734027
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, stable@vger.kernel.org, 
 Ernest Borowski <ernest.borowski.git@proton.me>, 
 Baolin Liu <liubaolin@kylinos.cn>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=3763;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=tCM+HPyJt5HLEoYDbAQxeMnIy02QMBJQnUQVNsLRuk8=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyt5e6zK5J5Msp2lnXyrTVMCFt8UdvnVIPQrHenLq9df
 cjkyhmxjlIWBjEuBlkxRZaO/zdCfEK+fVoWp9UHM4eVCWQIAxenAEyESYHhn/nq1/rs2/hUmhS+
 Cdz+zTlx/09jc8HkhG+vRZcuqJ9n8JKRYeOcEwabxIvuNoste6XRyh+/WLpw9nm/lQuVWA48qln
 szQoA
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
ntfs_available_clusters_count(), which patch 3 calls, and uses
ntfs_rl_punch_hole(), which patch 9 renames. I will rebase whichever
lands second.

[1] https://lore.kernel.org/all/tencent_DEBEA5691557400C67C2D73D54FA91054305@qq.com/
[2] https://lore.kernel.org/all/20261222114623.154272-1-rich.varone271@gmail.com/
[3] https://lore.kernel.org/all/20261221100654.1774911-1-baolin.liu@linux.dev/

---
Changes in v8:
- Patch 9: do not copy the runlist. Hyunchul had asked for that in v1,
  and v7 undid it, sorry. Also check that the range is in the runlist.
- New patch 11: refuse a store through a mapping that is older than
  the compressed flag.
- Patch 12 (was 11): write the data of a small file to disk when it
  leaves the MFT record, so that a failed write cannot lose it.
- Patch 14 (was 13): leave a gap without clusters alone.
- Patch 15 (was 14): correct the Fixes tag.
- New patch 16: $INDEX_ROOT stays resident on a crafted volume.
- Link to v7: https://patch.msgid.link/20261222-b4-ntfs-compress-fix-v7-0-f530d07951cd@proton.me

---
Ernest Borowski (16):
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
      ntfs: refuse a store through a mapping of a compressed file
      ntfs: do not write uninitialized pages after a short copy
      ntfs: return a short count when a compressed write fails midway
      ntfs: zero what a compressed write leaves before it
      ntfs: do not give a small compressed file 4 GiB of allocated size
      ntfs: keep $INDEX_ROOT resident whatever $AttrDef says

 fs/ntfs/attrib.c   | 157 ++++++++++++++++------
 fs/ntfs/attrib.h   |   2 +
 fs/ntfs/compress.c | 374 +++++++++++++++++++++++++++++++++++++++++------------
 fs/ntfs/ea.c       |   9 ++
 fs/ntfs/file.c     |  27 +++-
 fs/ntfs/runlist.c  |   4 +-
 fs/ntfs/runlist.h  |   2 +-
 7 files changed, 440 insertions(+), 135 deletions(-)
---
base-commit: 2b1076d090983d56320f6054f2b6c2141997429a
change-id: 20261121-b4-ntfs-compress-fix-2e6f17734027

Best regards,
--  
Ernest Borowski <ernest.borowski.git@proton.me>

