From: Ernest Borowski <ernest.borowski.git@proton.me>
Subject: [PATCH v6 00/11] ntfs: compressed write fixes
Date: Tue, 22 Dec 2026 01:25:29 +0100
Message-Id: <20261222-b4-ntfs-compress-fix-v6-0-3390e58438d8@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/43RzW7DIAwH8FepOI8NEz6SnfYe1Q5AnIVJJRWkq
 FOVdx+klyhapB1tzE9/yw+SMHpM5P30IBGzT34KpVAvJ+JGE76Q+r7UhDOuADhQK2iYh0TddLl
 GTIkO/k45qgG0bgTjmpSv5aW0V/b8+azTzX6jm6tVJ6xJSG00wY21Vcm31Q14n+vA6NM8xZ81W
 IYKPTNwYH9nyEAZRaGdsh0zXdN/XOM0T+H1gqRmyHyLHCySeUFkazrVMiGN0Xuk+Q/SFMRaZhq
 pjFHI94jYIvIAEXUdMG3b9UyDhD0iN8jRXbKs64Duh05LLcBtkWVZfgEoslAP/wEAAA==
X-Change-ID: 20261121-b4-ntfs-compress-fix-2e6f17734027
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, stable@vger.kernel.org, 
 Ernest Borowski <ernest.borowski.git@proton.me>, 
 Baolin Liu <liubaolin@kylinos.cn>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=2833;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=UMTTpKpUbU36NQUER95sOQTt5/l9J/DS/iCE4GBshII=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmzNw5VV90p+9WTYzsuMncb9bH/o3/aXKsJmumrqWduL7
 M9GT8jsKGVhEONikBVTZOn4fyPEJ+Tbp2VxWn0wc1iZQIYwcHEKwETatRh+swj+/vDy0yctr3i9
 8rnlpqw2fm0pwTeufZ9l83zisXthGxgZtuw5ZHQ0nt9Juu/x47o+lyMlkeuOMsuG92xheazE2i3
 OAgA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Writing to a compressed file on a volume whose free space is fragmented
overwrites other files, directory index blocks and MFT records.
ntfs_write_cb() asks for one contiguous run, gets a shorter one, and
still writes the whole compression block there. Patch 1 fixes that,
and the other patches fix bugs found while testing it. Patches 1 to 9
are unchanged since v5. Patches 10 and 11 are new.

Each patch has a reproducer in https://github.com/xerrni/linux-ntfs
(tests/ntfs_compressed_*.sh and tests/ntfs_punch_hole_errors.sh), run
with KASAN, lockdep, UBSAN and fail-nth at every allocation site. All
fail on ntfs-next and pass with this series, except for a double unlock
in ntfs3, which one of them mounts to compare the data. It is fixed
by [1].

This series conflicts with the delalloc series in
ntfs_non_resident_attr_punch_hole(). I will rebase whichever lands
second.

[1] https://lore.kernel.org/all/tencent_DEBEA5691557400C67C2D73D54FA91054305@qq.com/

---
Changes in v6:
- New patch 10: the runlist of a damaged file can end after one cluster
  without anyone noticing. A compressed write to it then left a run
  of negative length. New reproducer:
  tests/ntfs_compressed_short_runlist.sh.
- New patch 11: writers that compete for the last clusters no longer all
  fail with -ENOSPC when there is room for some. New reproducer:
  tests/ntfs_compressed_enospc_race.sh.
- Link to v5: https://patch.msgid.link/20261221-b4-ntfs-compress-fix-v5-0-517df975741c@proton.me

---
Ernest Borowski (11):
      ntfs: allocate and write a compression block run by run
      ntfs: allow index root resizes in compressed directories
      ntfs: read pages past the initialized size of a compressed file as zeroes
      ntfs: do not consume delalloc reservations for compressed writes
      ntfs: fix compressed writes past 2 GiB
      ntfs: hold mrec_lock while a compressed write updates the mapping pairs
      ntfs: do not compress a file that has clusters allocated
      ntfs: keep the old compression block until the new one is in place
      ntfs: restore the runlist when a hole punch cannot be written
      ntfs: check that a one-cluster extent covers its attribute
      ntfs: reserve the clusters of a compression block before allocating

 fs/ntfs/attrib.c   | 151 +++++++++++++++++++++---------
 fs/ntfs/attrib.h   |   2 +
 fs/ntfs/compress.c | 262 ++++++++++++++++++++++++++++++++++++++---------------
 fs/ntfs/ea.c       |   9 ++
 fs/ntfs/file.c     |   9 ++
 fs/ntfs/runlist.c  |  57 +++++++-----
 fs/ntfs/runlist.h  |   6 +-
 7 files changed, 357 insertions(+), 139 deletions(-)
---
base-commit: 2b1076d090983d56320f6054f2b6c2141997429a
change-id: 20261121-b4-ntfs-compress-fix-2e6f17734027

Best regards,
--  
Ernest Borowski <ernest.borowski.git@proton.me>

