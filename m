From: Xiubo Li <xiubo.li@clyso.com>
Subject: [PATCH 00/11] cachefiles, fscache, netfs: fix wrong data read back
 from the cache
Date: Fri, 25 Dec 2026 12:55:26 +0100
Message-Id: <20261225-cachefiles-state-v1-0-583240f65562@clyso.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXM0QqCQBCF4VeRuXahnSzDV5EudsdTToTFzhaC+
 O6udflxOP9ChqQw6qqFEr5q+poKfF2RjGG6w+lQTHzgs2dunAQZcdMnzFkOGc7LEW3L8XSRSOX
 2TmWef8n++rd94gOS9w6t6wYA5CFEdAAAAA==
X-Change-ID: 20261224-cachefiles-state-1c3e772b58cb
To: David Howells <dhowells@redhat.com>, Paulo Alcantara <pc@manguebit.org>, 
 "Christian Brauner (Amutable)" <brauner@kernel.org>
Cc: netfs@lists.linux.dev, linux-fsdevel@vger.kernel.org, 
 ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798199734; l=4947;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=aqa4nI0NJck9NHE5BRjIQKtn0xR9mPsmCFToZlwC9o8=;
 b=l6nNtHdIk0qRIU6bdxWecL66KwKzenxIw86e5rSkkvqj+Nom2HGn3xbGJo7rVpDm6SCm18Z2W
 R8+CcVXJSZtCRqWJsoLoTGeNFF7WPl9/X4C5W4aMa+SWFGBkMCdoaGW
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On a ceph mount with "fsc", reads can return zeros or old data instead of
what the OSDs have, or fail with ENODATA.  Plain buffered I/O or mmap is
enough.  These are several bugs:

- cachefiles loses track of what the backing file has: for writes by
  fscache_write_to_cache() (patch 1), after a truncate (patch 2), after an
  invalidation (patch 3) and with parallel copies of read data (patch 4)
- the state on disk can claim more than there is (patches 5 and 6)
- failures of the cache lead to old data (patches 7, 9 and 10) or are
  returned to the application (patch 8)
- a tracepoint uses memory that was freed (patch 11)

Patch 6 needs patch 5.  Patch 1 needs "ceph: clear the page after the EOF
before writing it back" from the series "ceph: fix garbage and lost data
when a file grows", which should go in first.  Without it, garbage that an
application has stored after the EOF is read back when the file has grown.
cachefiles sometimes hid that before.

Test results on a KASAN and lockdep kernel, failures of the total number of
files tested, without and with both series:

+-------+---------------------------------------+-------------+-----------+
| patch | test                                  | before      | after     |
+-------+---------------------------------------+-------------+-----------+
| 1     | append to, extend, read cached files  | 133 of 1998 | 0 of 3000 |
| 2     | truncate, then write beyond the EOF   | 4 of 4      | 0 of 4    |
| 4     | parallel reads of an uncached file    | 3 of 8      | 0 of 16   |
| 5     | object not marked dirty on disk       | 30 of 40    | 0 of 40   |
| 6     | read-only use, remount, read a hole   | 6 of 6      | 0 of 6    |
| 6     | read-only use, crash, read a hole     | 8 of 8      | 0 of 8    |
| 7     | no memory for a cache write: old data | 8 of 8      | 0 of 8    |
| 8     | cache not usable: write fails         | 24 of 24    | 0 of 24   |
| 9     | failed invalidation, daemon restarted | 12 of 18    | 0 of 18   |
| 10    | failed write to the cache, read again | 15 of 16    | 0 of 16   |
| 11    | cache withdrawn, netfs_sreq event on  | crash       | ok        |
+-------+---------------------------------------+-------------+-----------+

Patch 3 has no reproducer of its own, see patch 4 for the test of both.

Random I/O with truncates and mmap showed no wrong data and no errors with
the series while the cache had enough space (84 runs).  With only the ceph
series, 34 of 84 runs failed.  xfstests fsx passes, too.

When the cache runs out of space, a read can still return zeros on very
rare occasions (2 of 4606 runs).  This is a bug in ext4, not in the cache:
if there is no space to split an extent when a direct write completes, ext4
zeroes the rest of the extent, including data of other writes that aren't
completed yet.  The traces of both cases show that, and it also happens
without cachefiles.  Ojaswin Mujoo is working on it:

https://lore.kernel.org/linux-ext4/20261220-ext4-endio-zero-bug-v3-0-4c55cd5fb5ae@linux.ibm.com

With patch 1 of that series there were no zeros, also when ENOSPC was
injected there (118 times in 168 runs; without it, 3 of 168 runs failed).

One run hit an oops in iov_iter_revert() when a copy to the cache was
retried.  That isn't new, and there is a fix from Kim Sondrup:

https://lore.kernel.org/netfs/20261203104718.2-1-kim@sondrup.io

Tested on v7.4 plus the current merge window, with ceph-client/testing and
the ceph series merged.

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
Xiubo Li (11):
      cachefiles: track the size of writes by fscache_write_to_cache()
      cachefiles: lower read_limit when the backing file is shortened
      cachefiles: reset the state of an object when it is invalidated
      cachefiles: fix the accounting of parallel copies of read data
      fscache: mark an object dirty that is opened for writing during lookup
      cachefiles: record on disk that the backing file got a hole
      fscache: report that a write to the cache failed for lack of memory
      netfs: read from the server if the cache can't be queried
      cachefiles: drop the old file if an invalidation fails
      fscache: report a failed write before the folios are released
      cachefiles: don't trace a write request that was freed

 fs/cachefiles/interface.c |  37 ++++++++++++--
 fs/cachefiles/internal.h  |   3 ++
 fs/cachefiles/io.c        | 122 +++++++++++++++++++++++++++++++++++++++++-----
 fs/cachefiles/namei.c     |   2 +-
 fs/cachefiles/xattr.c     |   7 +++
 fs/netfs/buffered_read.c  |  12 +++--
 fs/netfs/fscache_cookie.c |   6 ++-
 fs/netfs/fscache_io.c     |  18 ++++---
 8 files changed, 181 insertions(+), 26 deletions(-)
---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261224-cachefiles-state-1c3e772b58cb

Best regards,
--  
Xiubo Li <xiubo.li@clyso.com>

