From: Ernest Borowski <ernest.borowski.git@proton.me>
Subject: [PATCH 0/5] ntfs: compressed write fixes
Date: Thu, 10 Dec 2026 21:58:38 +0100
Message-Id: <20261210-b4-ntfs-compress-fix-v1-0-e47c6b90a93d@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMTQrCMBBGr1Jm7WAnlga8irhI4sRGMJVMKoXSu
 zupy/f9vA2ES2KBa7dB4W+SNGcFOnUQJpefjOmhDKY3I5Eh9APmGgXD/P4UFsGYVjQ8RrL2MvT
 Ggl610fjQ3u5/lsW/ONTmagvvhNEXl8PUoqY8H97Ma4V9/wF5x0rwmQAAAA==
X-Change-ID: 20261121-b4-ntfs-compress-fix-2e6f17734027
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, stable@vger.kernel.org, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=2287;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=T2okxp8MvA+rq+KPMAjOuhVplIYE7Nh2JKvjo0WF53U=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmxpoXp1w4Y9j38WKrXfTNfaMO/Nvh8O1zyLVV9vjajYk
 HJ+m6hlRykLgxgXg6yYIkvH/xshPiHfPi2L0+qDmcPKBDKEgYtTACbi58LwV6Bb+NGeIwnMx1Jm
 PPbccDAi/X350eP/xeV+rL14h1+yPojhf84Jz4tXU27W3zjZVdD8ldHOakZRqZBCyYaDH9S2ntZ
 fxQgA
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Writing to a compressed file on a volume whose free space is fragmented
overwrote other files, directory index blocks and MFT records:
ntfs_write_cb() asked for one contiguous run, got a shorter one, and
still wrote the whole compression block there (patch 1). Testing
it found two more bugs: files could not be created in a compressed
directory (patch 2), and an extending write read the pages past
the initialized size out of the compressed data and failed with -EIO
(patch 3).

Patches 4 and 5 fix the accounting and the error path
of ntfs_write_cb(). Compressed writes allocated as if they consumed
a delayed allocation reservation, which dropped other files'
reservations and let their writeback fail with -ENOSPC. A failure after
the old compression block was punched lost the block.

The reproducers are in https://github.com/xerrni/linux-ntfs:
tests/ntfs_compressed_frag_write.sh, tests/ntfs_compressed_dir.sh,
tests/ntfs_compressed_stages.sh and
tests/ntfs_compressed_write_errors.sh.

They fail on ntfs-next. With this series all four pass on a kernel with
KASAN, lockdep and UBSAN, with 512-byte and 4 KiB clusters. They cover
the fragmented-volume write (kernel driver alone, and appending
to a file ntfs-3g created), operations in a compressed directory,
a buffered write that holds the free space next to a compressed write,
and allocation failures injected with fail-nth at every fault site
of a compressed overwrite. The files read back intact in ntfs, ntfs-3g
and ntfs3, and ntfsck -n reports no errors.

---
Ernest Borowski (5):
      ntfs: allocate and write a compression block run by run
      ntfs: allow index root resizes in compressed directories
      ntfs: read pages past the initialized size of a compressed file as zeroes
      ntfs: do not consume delalloc reservations for compressed writes
      ntfs: keep the old compression block until the new one is in place

 fs/ntfs/attrib.c   |  10 ++-
 fs/ntfs/compress.c | 256 ++++++++++++++++++++++++++++++++++++++++++-----------
 2 files changed, 210 insertions(+), 56 deletions(-)
---
base-commit: 4c99144c5e44ef57c3f620b0e0451f6e61780800
change-id: 20261121-b4-ntfs-compress-fix-2e6f17734027

Best regards,
--  
Ernest Borowski <ernest.borowski.git@proton.me>

