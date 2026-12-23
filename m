From: Xiubo Li <xiubo.li@clyso.com>
Date: Wed, 23 Dec 2026 09:55:40 +0100
Subject: [PATCH v3 1/2] ceph: handle a NULL oldest snap context in
 writeback
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-b4-ceph-fix-null-oldest-snapc-new-v3-1-40b4e2512a43@clyso.com>
References: <20261223-b4-ceph-fix-null-oldest-snapc-new-v3-0-40b4e2512a43@clyso.com>
In-Reply-To: <20261223-b4-ceph-fix-null-oldest-snapc-new-v3-0-40b4e2512a43@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>, Sage Weil <sage@newdream.net>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798016148; l=5383;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=5SUgxNdJSLjy5KaPshzE1N7XV2blaUk1AdoUXHWSvrg=;
 b=aEqskQOWN+PxAymqWCaNenoKDFrV2YbsVBwiPQc2C4xrXgVZB+b6hfAtMwFRObLzDILR+Kt8P
 F93C2AHc03eBsPEcO+pVd13B9pbfbnXYLP5f0Q7Pof0qhojSQ10eNYp
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

get_oldest_context() returns NULL when the inode has no dirty capsnaps
and no head writeback references.  That is a legal return value that
context_is_writeable_or_written() handles explicitly, but
ceph_find_incompatible() and write_folio_nounlock() dereference the
returned pointer without checking:

  BUG: kernel NULL pointer dereference, address: 0000000000000008
  #PF: supervisor read access in kernel mode
  ...
  RIP: 0010:ceph_find_incompatible+0x75/0x1d0 [ceph]

Skip the sequence comparison when there is no oldest context: with no
dirty accounting there is nothing for the folio's snap context to
conflict with and the folio is writable.  In write_folio_nounlock()
also fill the writeback ctl with the inode's current size and truncate
state in that case, since get_oldest_context() only fills it on the
capsnap and head paths and the uninitialized ctl would otherwise be
used for the EOF check and the OSD request.  Read the truncate state
under i_ceph_lock, as get_oldest_context() does, so that a racing
ceph_fill_file_size() cannot pair a new truncate_seq with an old
truncate_size.

Such folios are left behind by a session loss: ceph_purge_inode_cap()
removes all cap_snaps of the inode, but the dirty folios referencing
their snap contexts survive in the page cache.  With the NULL
dereference gone, a later write to one of them writes it back from
ceph_find_incompatible().  Once the session has reconnected and the
inode has a new auth cap, ceph_put_wrbuffer_cap_refs() then finds no
cap_snap for the folio and trips WARN_ON_ONCE(ci->i_auth_cap); so it
does when such a folio is truncated or invalidated, or when its
writeback was in flight across the purge.
Nothing is left to account for in that case: drop the warning.
ceph_writepages_start() still never writes such folios back, as it only
writes the folios of the oldest context with dirty data.

Tested on a KASAN kernel against a vstart cluster (1 active and 2
standby MDS).  Orphaned folios were made by evicting the client
without blocklisting it while a cap_snap still had dirty pages, then
one of them was written to:

  base:        NULL pointer dereference in ceph_find_incompatible()
  this patch:  the write succeeds and writes the folio back, its
               writeback finds no cap_snap, no warning

Fixes: a6d37ccdd240 ("ceph: remove the capsnaps when removing caps")
Cc: stable@vger.kernel.org
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/addr.c | 21 +++++++++++++++++++--
 fs/ceph/caps.c | 13 ++++++++++---
 2 files changed, 29 insertions(+), 5 deletions(-)

diff --git a/fs/ceph/addr.c b/fs/ceph/addr.c
index 66aeb41d0a73..70710bfb1960 100644
--- a/fs/ceph/addr.c
+++ b/fs/ceph/addr.c
@@ -1089,7 +1089,7 @@ static int write_folio_nounlock(struct folio *folio,
 		return 0;
 	}
 	oldest = get_oldest_context(inode, &ceph_wbc, snapc);
-	if (snapc->seq > oldest->seq) {
+	if (oldest && snapc->seq > oldest->seq) {
 		doutc(cl, "%llx.%llx folio %p snapc %p not writeable - noop\n",
 		      ceph_vinop(inode), folio, snapc);
 		/* we should only noop if called by kswapd */
@@ -1100,6 +1100,23 @@ static int write_folio_nounlock(struct folio *folio,
 	}
 	ceph_put_snap_context(oldest);
 
+	if (!oldest) {
+		/*
+		 * No dirty capsnap and no head writeback refs: there is
+		 * nothing to conflict with and the folio is writable.
+		 * Fill in the ctl as for the head context, since
+		 * get_oldest_context() only does so on the capsnap and
+		 * head paths.
+		 */
+		spin_lock(&ci->i_ceph_lock);
+		ceph_wbc.i_size = i_size_read(inode);
+		ceph_wbc.truncate_size = ci->i_truncate_size;
+		ceph_wbc.truncate_seq = ci->i_truncate_seq;
+		spin_unlock(&ci->i_ceph_lock);
+		ceph_wbc.size_stable = false;
+		ceph_wbc.head_snapc = true;
+	}
+
 	/* is this a partial page at end of file? */
 	if (page_off >= ceph_wbc.i_size) {
 		doutc(cl, "%llx.%llx folio at %lu beyond eof %llu\n",
@@ -2308,7 +2325,7 @@ ceph_find_incompatible(struct folio *folio)
 		 * context!  is it writeable now?
 		 */
 		oldest = get_oldest_context(inode, NULL, NULL);
-		if (snapc->seq > oldest->seq) {
+		if (oldest && snapc->seq > oldest->seq) {
 			/* not writeable -- return it for the caller to deal with */
 			ceph_put_snap_context(oldest);
 			doutc(cl, " %llx.%llx folio %p snapc %p not current or oldest\n",
diff --git a/fs/ceph/caps.c b/fs/ceph/caps.c
index 83d98c6d27d5..748bcb69469e 100644
--- a/fs/ceph/caps.c
+++ b/fs/ceph/caps.c
@@ -3667,10 +3667,17 @@ void ceph_put_wrbuffer_cap_refs(struct ceph_inode_info *ci, int nr,
 
 		if (!capsnap) {
 			/*
-			 * The capsnap should already be removed when removing
-			 * auth cap in the case of a forced unmount.
+			 * The cap_snap may be gone even though the auth cap
+			 * is present: a session loss removes all cap_snaps
+			 * (ceph_purge_inode_cap()), but the dirty folios
+			 * referencing their contexts can survive in the
+			 * page cache.  Once the session reconnects and the
+			 * inode gets a new auth cap, those folios write
+			 * back and no longer find a matching cap_snap
+			 * here.  There is nothing left to account for.
 			 */
-			WARN_ON_ONCE(ci->i_auth_cap);
+			doutc(cl, "%p %llx.%llx snapc %p no cap_snap\n",
+			      inode, ceph_vinop(inode), snapc);
 			goto unlock;
 		}
 

-- 
2.53.0

