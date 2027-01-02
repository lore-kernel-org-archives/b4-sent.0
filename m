From: Xiubo Li <xiubo.li@clyso.com>
Date: Sat, 02 Jan 2027 03:50:27 +0100
Subject: [PATCH] ceph: get the dirty range of a lazy I/O write in
 write_begin
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-ceph-lazyio-dirty-range-enomem-v1-1-989b4e4f0687@clyso.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXNQQqDMBCF4avIrDsQR1ToVUoXaTLWKTWRiS1V8
 e6muvzg8b8VEqtwgmuxgvJXksSQUV4KcL0NT0bx2UCGWlMaQsdjj2+7zBLRi04z6jHjEAcekJq
 uqhtTk7cV5Mio3MnvOLjdT6fP48Vu+ldh23bcgOGdggAAAA==
X-Change-ID: 20270102-ceph-lazyio-dirty-range-enomem-26f356052da3
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798858229; l=3528;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=wLd+rTzmwvEWPnsdHltvtMtkGO6T8yXqrqX87gycwHw=;
 b=C1dN67uBMG2zDf3fZplgTHMMW/Vyy1cbw9KrFaRjNeWrIG9gbsyBQ3OamZQJACZ+pEpjPlIWJ
 I+M368wUY4GA8ySvyiSDc+6erwDUeGfFO9wfpllYRhE5BX49MgWFDVZ
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

With lazy I/O the page around the data of a write may be stale: another
client may have written there.  So a lazy I/O write into part of a clean
folio gives it a dirty range, and writeback sends only that.

ceph_write_end() allocates the range, unless the folio was not read in.
If that fails, the whole folio is written back, and the stale bytes
overwrite the data of the other client.  A small GFP_NOFS allocation
hardly ever fails, but if it does the data is lost without an error.

Allocate the range in ceph_write_begin(), where the write can still fail
with -ENOMEM.  ceph_write_begin_noread() has mostly allocated it already,
and it was freed again if the folio turned out to be uptodate: pass it on
instead, and note in it whether the folio was read.

Tested with a test-only parameter that makes the allocations fail.  Client
A has a clean page cached, client B changes 100 bytes of it, then A writes
100 other bytes of the page while the allocation fails (KASAN kernel, both
mounts with -o lazyio, Ceph main 764a27d2e60b, 20 tries):

                           without this patch   with it
  write of A                         succeeds   -ENOMEM
  data of B lost                           20         0

With the patch A's write then works when it is tried again.

Fixes: 56102721df82 ("ceph: write back only the dirty bytes of a lazy I/O write")
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
The commit this fixes was merged after v7.4, so there is no Cc: stable.
---
 fs/ceph/addr.c | 27 ++++++++++++++++++++-------
 1 file changed, 20 insertions(+), 7 deletions(-)

diff --git a/fs/ceph/addr.c b/fs/ceph/addr.c
index 7ded6c7d5bc8..34903c43c0cb 100644
--- a/fs/ceph/addr.c
+++ b/fs/ceph/addr.c
@@ -91,6 +91,7 @@ struct ceph_dirty_range {
 	struct ceph_snap_context *snapc;
 	unsigned int start, end;	/* dirty bytes within the folio */
 	bool whole;			/* dirtied as a whole after all */
+	bool noread;			/* from ceph_write_begin_noread() */
 	struct rcu_head rcu;
 };
 
@@ -2557,13 +2558,25 @@ static int ceph_write_begin(const struct kiocb *iocb,
 		}
 	}
 
-	if (noread) {
-		/* not read: ceph_write_end() starts or widens the range */
-		*fsdata = dr;
-	} else {
-		kfree(dr);
-		folio_wait_private_2(*foliop); /* [DEPRECATED] */
+	/*
+	 * ceph_write_end() starts the range of a clean folio, and cannot fail
+	 * the write any more: get it now, or the folio would go out whole,
+	 * other clients' data with it.
+	 */
+	if (lazy && !dr && !folio_test_dirty(*foliop) && !IS_ENCRYPTED(inode)) {
+		dr = kmalloc_obj(*dr, GFP_NOFS);
+		if (!dr) {
+			folio_unlock(*foliop);
+			folio_put(*foliop);
+			*foliop = NULL;
+			return -ENOMEM;
+		}
 	}
+	if (dr)
+		dr->noread = noread;
+	*fsdata = dr;
+	if (!noread)
+		folio_wait_private_2(*foliop); /* [DEPRECATED] */
 	WARN_ON_ONCE(!folio_test_locked(*foliop));
 	return 0;
 }
@@ -2582,7 +2595,7 @@ static int ceph_write_end(const struct kiocb *iocb,
 	struct ceph_client *cl = ceph_inode_to_client(inode);
 	struct ceph_dirty_range *dr = fsdata;
 	bool check_cap = false, was_dirty, lazy = ceph_file_is_lazy(file);
-	bool noread = dr;
+	bool noread = dr && dr->noread;
 
 	doutc(cl, "%llx.%llx file %p folio %p %d~%d (%d)\n", ceph_vinop(inode),
 	      file, folio, (int)pos, (int)copied, (int)len);

---
base-commit: 5f079b892c317c89c2dbc0d0135e55b33d11a9dc
change-id: 20270102-ceph-lazyio-dirty-range-enomem-26f356052da3

Best regards,
--  
Xiubo Li <xiubo.li@clyso.com>

