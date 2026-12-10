From: Ernest Borowski <ernest.borowski.git@proton.me>
Subject: [PATCH v2 0/2] ntfs: zero the old end-of-file folio before the
 file grows
Date: Thu, 10 Dec 2026 21:23:50 +0100
Message-Id: <20261210-ntfs-write-pagecache-extend-v2-0-3d196ecae3a0@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32OQQ7CIBBFr2JYO1poQltX3sN0AXQomAgNYK1pe
 nehxq3LN/l581YSMViM5HJYScDZRutdBnY8EGWEGxHskJmwinHKqhZc0hFewSaESYyohDIIuCR
 0AzSs5V3V8YZqTbJhCqjtsttv/ZfjU95RpaIsCykiggzCKVNORX7eP7isLANjY/LhvffNtIh+K
 d3flJkChYHXjWxFTWnFr1PwybvTA0m/bdsHk9QXT/kAAAA=
X-Change-ID: 20261208-ntfs-write-pagecache-extend-7286909671ff
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, stable@vger.kernel.org, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=2533;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=ULjU5d+quy8HB+EUdRfA09GOyplHk+9oAhqBCLDtYgY=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmxprrDllZpS37XffzzEGlp7TI27de61UwvvT7juf2Hzx
 N03Hn1Y1lHKwiDGxSArpsjS8f9GiE/It0/L4rT6YOawMoEMYeDiFICJTFJn+GepL3j44r1339Zr
 zazOqTyxYom/UMv23bdkthqG/ZA72aHFyPDv8l71MIs4zwKtSo+1t38/Cbrhwqjcv2nK3co5yVw
 mj3kA
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A store through a shared mapping into the folio that holds the end
of file can be lost, or bytes stored past the end of file can become
file data, when the file grows. Writes, truncate, fallocate and
the stream write ioctl raise i_size before they write-protect and zero
that folio, or never write-protect it. Patch 1 fixes writes, and
patch 2 fixes truncate, fallocate and the stream write ioctl. Under
the invalidate lock, both write-protect the old end-of-file folio and
zero it up to the new size or the end of the folio before the size goes
up. They keep the lock until the size update and any zeroing that
follows it are done, so a later store waits in ->page_mkwrite() until
then.

The reproducers are in https://github.com/xerrni/linux-ntfs:
tests/eof_folio_race.sh, tests/mmap_eof_extend.sh and
tests/mmap_store_after_extend.py. On ntfs-next they fail 48 of 101,
8 of 265 and 6 of 95 checks. With this series all pass.

Changes in v2:
- Write-protect and zero the old end-of-file folio before the size goes
  up instead of unmapping it after the size change. v1 still lost
  a store made through a writable PTE between the two size updates
  of a write.
- Hold the invalidate lock across both size updates of a write.
- New patch 2 for truncate, fallocate and the stream write ioctl, which
  had the same window. It removes ntfs_pagecache_extend().
- Patch 1 now has Fixes: b041ca562526, the commit that started raising
  the size before the copy.
- Write-protecting avoids the read faults that the unmap of v1 caused
  in other mappings. A 100-byte append to a file that is mapped and read
  on another CPU takes about 800 ns, against about 650 ns without
  the series and about 3800 ns with v1 (medians of 10 runs
  on a non-debug kernel).
- Link to v1: https://patch.msgid.link/20261209-ntfs-write-pagecache-extend-v1-1-d637b8a31106@proton.me

---
Ernest Borowski (2):
      ntfs: zero the old end-of-file folio before a write extends the file
      ntfs: zero the old EOF folio in truncate, fallocate and stream writes

 fs/ntfs/file.c         | 74 ++++++++++++++++++++++++++++++++++++--------------
 fs/ntfs/inode.c        |  5 ++--
 fs/ntfs/inode.h        |  2 ++
 fs/ntfs/named_stream.c |  3 ++
 fs/ntfs/stream.h       |  1 +
 5 files changed, 61 insertions(+), 24 deletions(-)
---
base-commit: 4c99144c5e44ef57c3f620b0e0451f6e61780800
change-id: 20261208-ntfs-write-pagecache-extend-7286909671ff

Best regards,
--  
Ernest Borowski <ernest.borowski.git@proton.me>

