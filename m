From: Xiubo Li <xiubo.li@clyso.com>
Subject: [PATCH 0/3] ceph: fix garbage and lost data when a file grows
Date: Fri, 25 Dec 2026 05:54:49 +0100
Message-Id: <20261225-ceph-eof-page-v1-0-67834e1d1060@clyso.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ5AMBSE4avIW2tCU5SriAU1eBY0LSIRd1csv
 0zmv8jDMTxV0UUOB3tel4A0jshM7TJCcB9MMpF5KqUSBnYSWAdh2zBqo7OiKFWvNCh8rMPA59e
 rm99+72aY7Y3QfT9i3eUZcQAAAA==
X-Change-ID: 20261224-ceph-eof-page-8c857794d48e
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: Max Kellermann <max.kellermann@ionos.com>, 
 David Howells <dhowells@redhat.com>, ceph-devel@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798174496; l=2907;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=QVitB9HobTkM832CwZDJHTwsbVHTI+0DJG5OSbJMbgM=;
 b=e9/CoxcP4Pjn5M0zHBvvVNGKo2WEpK2R9dB9Ylfks8Y0MwEHVskePSXwRx+qgijz6CSuEbnG4
 MGI5aeNS6/4B+NJuFM3ogjvU1htkc7aJkpcp11RIjvIBUD1kJL5Wh4s
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

An application can store something after the EOF through a shared mapping.
ceph never cleans that up, so when the file grows, garbage appears in it
instead of zeros, also on the OSDs.  With a snapshot, data that is stored
after the file has grown can get lost.  This doesn't need "fsc".

- Patch 1 cleans up the page at the old EOF when the file grows.  It also
  fixes copy_file_range() making a file shorter that somebody else has
  extended meanwhile.
- Patch 2 clears what is after the EOF when the page is written back.  It
  needs patch 1.
- Patch 3 fixes old data being read from the cache ("fsc") after a file was
  truncated.

Test results on a KASAN and lockdep kernel, failures of the total number of
files tested, without and with this series:

+-------+------------------------------------------+----------+---------+
| patch | test                                     | before   | after   |
+-------+------------------------------------------+----------+---------+
| 1     | store after the EOF, then grow the file  | 42 of 42 | 0 of 42 |
| 1     | same, with writeback at that time        | 18 of 18 | 0 of 18 |
| 1     | store after a snapshot and growing: lost | 20 of 20 | 0 of 20 |
| 1     | write during copy_file_range(): lost     | 8 of 8   | 0 of 8  |
| 1     | xfstests fsx -e 1 (as generic/363)       | 5 of 5   | 0 of 5  |
| 1     | same, mounted with "copyfrom"            | 5 of 5   | 0 of 5  |
| 2     | store after the EOF, fsync, then grow    | 16 of 16 | 0 of 16 |
| 2     | same, encrypted file without "fsc"       | 8 of 8   | 0 of 8  |
| 3     | truncate to 0 right after a read, grow   | 16 of 16 | 0 of 32 |
+-------+------------------------------------------+----------+---------+

Random I/O with truncates and mmap showed no wrong data without "fsc" (84
runs, and 40 on encrypted files), and KASAN and lockdep are quiet.  fsx
with O_DIRECT passes as before.

With "fsc", reads can still return wrong data or fail with ENODATA because
of bugs in cachefiles and fscache.  These are fixed by a separate series,
"cachefiles, fscache, netfs: fix wrong data read back from the cache".  It
needs patch 2, so this one should go in first.

Based on ceph-client/testing.

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
Xiubo Li (3):
      ceph: clean up the page at the old EOF when a file grows
      ceph: clear the page after the EOF before writing it back
      ceph: truncate the page cache before resizing the fscache cookie

 fs/ceph/addr.c  | 104 ++++++++++++++++++++++++++++++++++++++++++++++++++++++++
 fs/ceph/file.c  |  27 ++++++++++++---
 fs/ceph/inode.c |  12 ++++++-
 fs/ceph/super.h |   2 ++
 4 files changed, 139 insertions(+), 6 deletions(-)
---
base-commit: 44e42d117715711c86ac37ede5a11e52dc819903
change-id: 20261224-ceph-eof-page-8c857794d48e

Best regards,
--  
Xiubo Li <xiubo.li@clyso.com>

