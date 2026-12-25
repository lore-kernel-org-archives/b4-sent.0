From: Xiubo Li <xiubo.li@clyso.com>
Date: Fri, 25 Dec 2026 05:54:52 +0100
Subject: [PATCH 3/3] ceph: truncate the page cache before resizing the
 fscache cookie
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-ceph-eof-page-v1-3-67834e1d1060@clyso.com>
References: <20261225-ceph-eof-page-v1-0-67834e1d1060@clyso.com>
In-Reply-To: <20261225-ceph-eof-page-v1-0-67834e1d1060@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: Max Kellermann <max.kellermann@ionos.com>, 
 David Howells <dhowells@redhat.com>, ceph-devel@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798174496; l=2087;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=h5Cri0PldOUGZI8EGHHjee2bX7q/xpVHtJys1vJadw0=;
 b=O6ygdqEP1QROIktj+Au+142ecg1ZcxSRshKeeFhUn3GMRpwoBzepA/sUNnBHsCKdiBDvYpo71
 IR9hkEnar4SC+qsepWEQK7Af5D3E1pY2a4ecYJ1dwgqy84GaBOr6ZHM
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

__ceph_do_pending_vmtruncate() shortens the file in the cache first and
truncates the page cache after that.  Folios that are being copied to the
cache at that time, after a read or by writeback, get there after the file
was shortened.  When the file grows again, the old data is read back from
the cache:

  - read 64k at 0 of a file that isn't cached yet
  - ftruncate() to 0, write 64k at 1M, drop the page cache
  - ftruncate() to 2M, read 64k at 0: the data from before the truncate

Truncate the page cache first.  That waits for the copies of the folios
that go away.  Also wait for that of the folio which is cut in the middle.

The above, on a KASAN and lockdep kernel, returned the old data for 16 of
16 files before, and for 0 of 32 with this series.

Fixes: 400e1286c0ec ("ceph: conversion to new fscache API")
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/addr.c  | 2 ++
 fs/ceph/inode.c | 6 +++++-
 2 files changed, 7 insertions(+), 1 deletion(-)

diff --git a/fs/ceph/addr.c b/fs/ceph/addr.c
index 37b1c34d77af..44307999c4c4 100644
--- a/fs/ceph/addr.c
+++ b/fs/ceph/addr.c
@@ -325,6 +325,8 @@ static void ceph_invalidate_folio(struct folio *folio, size_t offset,
 			    folio_clear_dirty_for_io(folio))
 				ceph_folio_drop_dirty(inode, folio);
 		}
+		/* the cache may still be getting the bytes that are cut off */
+		folio_wait_private_2(folio); /* [DEPRECATED] */
 		return;
 	}
 
diff --git a/fs/ceph/inode.c b/fs/ceph/inode.c
index ececb401d0c9..5003be04e4f2 100644
--- a/fs/ceph/inode.c
+++ b/fs/ceph/inode.c
@@ -2459,8 +2459,12 @@ void __ceph_do_pending_vmtruncate(struct inode *inode)
 	      ci->i_truncate_pending, to);
 	spin_unlock(&ci->i_ceph_lock);
 
-	ceph_fscache_resize(inode, to, shrank);
+	/*
+	 * This waits for folios being copied to the cache, so that they don't
+	 * get there after it was resized.
+	 */
 	truncate_pagecache(inode, to);
+	ceph_fscache_resize(inode, to, shrank);
 
 	spin_lock(&ci->i_ceph_lock);
 	if (to == ceph_get_truncate_pagecache_size(ci)) {

-- 
2.53.0

