From: Ernest Borowski <ernest.borowski.git@proton.me>
Subject: [PATCH v9 00/16] ntfs: compressed write fixes
Date: Thu, 31 Dec 2026 18:11:32 +0100
Message-Id: <20261231-b4-ntfs-compress-fix-v9-0-42fb848c3f49@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/43RzW6EIBQF4FeZsC4tl39m1fdougC8VpuMTsSaa
 Sa+e8HZWFsTlxcuX84Jd5JwaDGR8+lOBpza1PZdHtzTicTGdx9I2yrPhDOuATjQIGk31onG/nI
 dMCVatzfKUddgjJCMG5Kf5pt8vLBv7485fYVPjGOxykbwCWkYfBebclTIl8Xt8DaWhaZNYz98L
 8EmKNAjAwf2f4YJKKMoTdTBMe9E9Xod+rHvni9ISoaJr5GdIhPPiLLeacuk8t5sEXEEERkJgXm
 htPca+RaRa0TtILLUAW+tq5gBBVtErZC9f5lUqQOmqp1RRkLcInqN8B1EZ0QIx1BZKWxlt4g5g
 piM1EqwXMYpiH9+xx5BbKlTWbBaOSbgV5J5nn8Ak0iacc4CAAA=
X-Change-ID: 20261121-b4-ntfs-compress-fix-2e6f17734027
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, stable@vger.kernel.org, 
 Ernest Borowski <ernest.borowski.git@proton.me>, 
 Baolin Liu <liubaolin@kylinos.cn>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=4689;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=Pd/jAdqxAp+bxgfQn8GOWsvlbFKL9IlmC4kKPF1Fn0k=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyznqM1DnJxx1/urLPbm1gZHWUTt2yS/jeuM0H+mwU7z
 s9t3aHbUcrCIMbFICumyNLx/0aIT8i3T8vitPpg5rAygQxh4OIUgIlE5jP8T01Jk6roZJrgWm2R
 6Xy1cWVds70Gz8n6Y8+SjPb1VNzSYvgrv9D1Cpea1g3ue0zFKjefPOi5cGuClPf6E2vv+7DfTVd
 jAQA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Writing to a compressed file on a volume whose free space is fragmented
overwrites other files, directory index blocks and MFT records.
ntfs_write_cb() asks for one contiguous run, gets a shorter one, and
still writes the whole compression block there. Patch 3 fixes that, and
the other patches fix bugs found while testing it.

The reproducers are in https://github.com/xerrni/linux-ntfs
(tests/*compressed_*.sh and tests/ntfs_punch_hole_errors.sh). One
of them, ntfs_compressed_reread, needs patch 1 of Baolin Liu's large
folio series [2]. That patch applies on top of this series as it is.
Please take it together with this series, which lets some writes succeed
that fail today and that depend on correct reads. The series applies
to ntfs-next ac9b790b8ed.

Patch 10 of v6 is gone. Richard Varone's fix for the same bug
is in ntfs-next now [1].

This series conflicts with the delalloc series
in ntfs_non_resident_attr_punch_hole(). That one also replaces
ntfs_available_clusters_count(), which patch 4 calls, and uses
ntfs_rl_punch_hole(), which patch 9 renames. I will rebase whichever
lands second. It also conflicts with [2] in compress.c and file.c.

[1] https://lore.kernel.org/all/20261222114623.154272-1-rich.varone271@gmail.com/
[2] https://lore.kernel.org/all/20261223071424.2567274-1-baolin.liu@linux.dev/

---
Changes in v9:
- Patch 1 (was 8): move it to the front. Patch 6 fixes the read error
  that stops most writes to such a file, so it must come later.
  The message now says what goes wrong.
- Patch 9: no error message when memory runs out. Patch 13: Cc stable.
- Patch 14: do not write the block again that the previous write ended
  in, and look up mapped clusters under the shared lock. In v8, writes
  with gaps between them took 1.7 times as long as without the series.
  Also zero cached pages past the end of the file, so that old data
  in the last block cannot become file data.
- Patch 16: use the check for resident-only attributes that is there
  already, and cover all of them (was: $INDEX_ROOT only).
- Link to v8: https://patch.msgid.link/20261222-b4-ntfs-compress-fix-v8-0-5d8186590318@proton.me

Changes in v8:
- Patch 9: do not copy the runlist. Hyunchul had asked for that in v1,
  and v7 undid it, sorry. Also check that the range is in the runlist.
- New patch 11: refuse a store through a mapping that is older than
  the compressed flag.
- Patch 12 (was 11): write the data of a small file to disk when
  it leaves the MFT record, so that a failed write cannot lose it.
- Patch 14 (was 13): leave a gap without clusters alone.
- Patch 15 (was 14): correct the Fixes tag.
- New patch 16: $INDEX_ROOT stays resident on a crafted volume.
- Link to v7: https://patch.msgid.link/20261222-b4-ntfs-compress-fix-v7-0-f530d07951cd@proton.me

To: Namjae Jeon <linkinjeon@kernel.org>
To: Hyunchul Lee <hyc.lee@gmail.com>
To: Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev

---
Ernest Borowski (16):
      ntfs: do not compress a file that has clusters allocated
      ntfs: do not consume delalloc reservations for compressed writes
      ntfs: allocate and write a compression block run by run
      ntfs: reserve the clusters of a compression block before allocating
      ntfs: allow index root resizes in compressed directories
      ntfs: read pages past the initialized size of a compressed file as zeroes
      ntfs: fix compressed writes past 2 GiB
      ntfs: hold mrec_lock while a compressed write updates the mapping pairs
      ntfs: keep the old compression block until the new one is in place
      ntfs: restore the runlist when a hole punch cannot be written
      ntfs: refuse a store through a mapping of a compressed file
      ntfs: do not write uninitialized pages after a short copy
      ntfs: return a short count when a compressed write fails midway
      ntfs: zero what a compressed write leaves before it
      ntfs: do not give a small compressed file 4 GiB of allocated size
      ntfs: keep attributes resident that must be, whatever $AttrDef says

 fs/ntfs/attrib.c   | 159 +++++++++++++++------
 fs/ntfs/attrib.h   |   2 +
 fs/ntfs/compress.c | 398 ++++++++++++++++++++++++++++++++++++++++-------------
 fs/ntfs/ea.c       |   9 ++
 fs/ntfs/file.c     |  27 +++-
 fs/ntfs/inode.c    |   1 +
 fs/ntfs/inode.h    |   3 +
 fs/ntfs/runlist.c  |   4 +-
 fs/ntfs/runlist.h  |   2 +-
 9 files changed, 460 insertions(+), 145 deletions(-)
---
base-commit: ac9b790b8ed2d225382caa0d815b68bcdf4bac1e
change-id: 20261121-b4-ntfs-compress-fix-2e6f17734027

Best regards,
--  
Ernest Borowski <ernest.borowski.git@proton.me>

