From: Xiubo Li <xiubo.li@clyso.com>
Date: Sun, 20 Dec 2026 11:12:31 +0100
Subject: [PATCH 5/6] ceph: initialize the stats and layout of a new inode
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-ceph-fragtree-leaf-v1-5-4e07e45bd766@clyso.com>
References: <20261220-ceph-fragtree-leaf-v1-0-4e07e45bd766@clyso.com>
In-Reply-To: <20261220-ceph-fragtree-leaf-v1-0-4e07e45bd766@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797761553; l=4233;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=6gNMU2wJ29c0VL8Vklg0x2ruValqr5BFTVBXijzSnfI=;
 b=/nSpllxNvJAtymJv1WgeFz61U0GfEykGOlNfHphA4ElU/BkebxA9G9pPUDeL3Ey0jiYFRf9YW
 qLNVfQqw8QODHwczUb8em5uJCqpg088rpO7plHLRQS5LOIccd6evd5O
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ceph_alloc_inode() leaves i_files, i_subdirs, i_rbytes, i_rfiles,
i_rsubdirs, i_rsnaps, i_rctime, i_snap_btime, i_dir_pin and the
scalar fields of i_layout unset.  ceph_inode_cachep has a
constructor, so init_on_alloc does not clear its objects either (see
slab_want_init_on_alloc()), and ceph_evict_inode() does not reset
these fields: a new inode starts with the values of the inode that
used the slab object before.

An inode filled from an MDS reply does not show this, as
ceph_fill_inode() sets them on the first fill (the recursive stats and
the pin only for a directory, the only kind of inode that reads
them).  The snapdir inode is never filled: ceph_get_snapdir() only
sets i_rbytes, and __ceph_do_getattr() returns early for it.  Yet
for a ".snap" directory

 - getattr reports st_nlink as 2 + i_subdirs,
 - ceph_alloc_readdir_reply_buffer() sizes the LSSNAP reply buffer
   from i_files + i_subdirs, and
 - the ceph.dir.*, ceph.dir.layout* and ceph.snap.btime vxattrs
   read the other fields.

ceph_alloc_inode() has not set these fields since it was added, and
the ceph.dir.* vxattrs could read them from the start; the st_nlink
of directories came later with commit 8c6286f1c697 ("ceph: fix
st_nlink stat for directories").

Initialize them all when the inode is allocated: i_dir_pin to
-ENODATA, as the reply parser does when the MDS sends no pin, and
i_layout to "no layout" (pool_id -1), as ceph_file_layout_from_legacy()
does for an all-zero layout.  The LSSNAP reply buffer of a ".snap"
directory then always starts at one page, as for an empty directory:
a directory with more snapshots than fit in a page is listed in
several LSSNAP requests, each starting after the last name of the one
before, instead of in one request sized from stale counts.

Checked on a 7.4.0-rc2 VM (testing 52117d176e39), vstart cluster,
".snap" of a directory with 2 subdirectories and 1 file, on a fresh
mount.  "poison" sets the fields above to 0x5a... at the top of
ceph_alloc_inode(), as a reused slab object may hold them:

  +-------------------------+----------+----------------------------+
  | module                  | nlink    | ceph.dir.* / pin / btime   |
  +-------------------------+----------+----------------------------+
  | testing + poison        | 5921372  | 0x5a... values             |
  | this patch + poison     | 2        | 0 / ENODATA / ENODATA      |
  +-------------------------+----------+----------------------------+

Without injection, after evicting a directory with 30 subdirectories
and opening a new ".snap" inode 20 times, st_nlink of ".snap" was 4
every time on testing and 2 every time with this patch.

Listing ".snap" of a directory with 60 snapshots, more than fit in one
page, takes 4 LSSNAP requests with this patch, each continuing after
the last name of the one before, and returns all 60 names once, five
times in a row.  While snapshots were removed and created during the
listings, 201 listings with this patch (538 LSSNAP requests) and 203
on testing (544) showed no name twice and none of the kept snapshots
missing.

Fixes: 355da1eb7a1f ("ceph: inode operations")
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/inode.c | 13 +++++++++++++
 1 file changed, 13 insertions(+)

diff --git a/fs/ceph/inode.c b/fs/ceph/inode.c
index c7cf9e117600..e2cedce01519 100644
--- a/fs/ceph/inode.c
+++ b/fs/ceph/inode.c
@@ -661,10 +661,23 @@ struct inode *ceph_alloc_inode(struct super_block *sb)
 
 	ci->i_max_bytes = 0;
 	ci->i_max_files = 0;
+	ci->i_files = 0;
+	ci->i_subdirs = 0;
+	ci->i_rbytes = 0;
+	ci->i_rfiles = 0;
+	ci->i_rsubdirs = 0;
+	ci->i_rsnaps = 0;
+	memset(&ci->i_rctime, 0, sizeof(ci->i_rctime));
+	memset(&ci->i_snap_btime, 0, sizeof(ci->i_snap_btime));
+	ci->i_dir_pin = -ENODATA;
 	ci->i_subvolume_id = CEPH_SUBVOLUME_ID_NONE;
 
 	memset(&ci->i_dir_layout, 0, sizeof(ci->i_dir_layout));
 	memset(&ci->i_cached_layout, 0, sizeof(ci->i_cached_layout));
+	ci->i_layout.stripe_unit = 0;
+	ci->i_layout.stripe_count = 0;
+	ci->i_layout.object_size = 0;
+	ci->i_layout.pool_id = -1;
 	RCU_INIT_POINTER(ci->i_layout.pool_ns, NULL);
 
 	ci->i_fragtree = RB_ROOT;

-- 
2.53.0

