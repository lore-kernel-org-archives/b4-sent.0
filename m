From: Xiubo Li <xiubo.li@clyso.com>
Subject: [PATCH 0/6] ceph: fix fragtree rebuilds that drop delegated
 dirfrags
Date: Sun, 20 Dec 2026 11:12:26 +0100
Message-Id: <20261220-ceph-fragtree-leaf-v1-0-4e07e45bd766@clyso.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQrCMBBG4auUWTvQRAjWq4iLSfzTjkgtk7YUS
 u9u1OW3eG+nAlMUujY7GVYt+h4r3KmhNMjYg/VRTb71wXnXccI0cDbpZwP4BcnsJOZ4kXNIEqi
 GkyHr9pve7n+XJT6R5u+JjuMDWPwQinYAAAA=
X-Change-ID: 20261219-ceph-fragtree-leaf-1abfb8a36ca6
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797761553; l=2670;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=xwflPkAV0nPPrYVqoZaY5+OOd5AXCUva+AuugEZwcsI=;
 b=GnERyubRQKFZdKxrXdGjXju/6XcYLjl1a4EkpZnoggTjiVWbNsdIwVkUUrIKf3K5Ei6No4h4X
 5yn/hVajUZcA37C6w3prWFmpWzHmGKImZtPoJmqQEZAKNOHLXUsj2PY
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A kernel client keeps sending lookups for a directory spread over
several MDSs to the directory's auth MDS, which forwards each one,
when the directory's fragtree is uneven.  This was seen in the
CephFS qa test test_dist_tree_lookups_not_forwarded: the fragtree
was "*^3 001*^3 100*^3 111*^3", and about 435 of every ~1500 lookups
were forwarded in each pass over the directory.

Two bugs combine.  i_fragtree_nsplits is not initialized when the
inode is allocated, so on a kernel without init_on_alloc it can start
non-zero, never match the split count the MDS sends, and every reply
rebuilds the fragtree (patch 1).  The rebuild then deletes a leaf
unless it is a child of the split handled just before it.  In an
uneven tree that is often not the leaf's parent, so the leaves that
record a delegated dirfrag's auth MDS are lost (patch 4).

The fix for the rebuild walks the fragtree once per cached leaf, so
patches 2 and 3 first make that walk safe and cheap for any split the
MDS sends.  A split whose width wraps the "bits + split_by > 24"
check is accepted and makes every walk loop forever under
i_fragtree_mutex (patch 2).  The walk tries every child of a split in
turn, up to 16M for a split by 24; the child is computed directly
instead (patch 3).

Patch 5 fixes the same kind of gap as patch 1, found while checking
the other fields of a new inode: the directory stats and the layout
of the ".snap" inode, which is never filled from an MDS reply, keep
the values of the inode that used the slab object before, yet
getattr, the LSSNAP reply buffer sizing and the ceph.dir.* vxattrs
read them.

Patch 6 fixes the check that keeps the cached fragtree: it compares
only the number of splits and one split picked at random, so a
fragment merged and another one split, or split again by another
width, is missed and the stale tree stays until a reply carries a
dirfrag.  Every split is compared now.

---
Xiubo Li (6):
      ceph: initialize i_fragtree_nsplits when allocating an inode
      ceph: reject fragtree splits whose width wraps the depth check
      ceph: compute the child frag directly in __ceph_choose_frag()
      ceph: keep delegated dirfrag leaves when rebuilding the fragtree
      ceph: initialize the stats and layout of a new inode
      ceph: check every split before keeping the cached fragtree

 fs/ceph/inode.c | 122 +++++++++++++++++++++++++++++++++++++-------------------
 1 file changed, 82 insertions(+), 40 deletions(-)
---
base-commit: 52117d176e394dade7c2ef9d39db3d623f0d92cc
change-id: 20261219-ceph-fragtree-leaf-1abfb8a36ca6

Best regards,
--  
Xiubo Li <xiubo.li@clyso.com>

