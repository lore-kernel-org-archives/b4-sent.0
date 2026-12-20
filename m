From: Xiubo Li <xiubo.li@clyso.com>
Date: Sun, 20 Dec 2026 11:12:30 +0100
Subject: [PATCH 4/6] ceph: keep delegated dirfrag leaves when rebuilding
 the fragtree
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-ceph-fragtree-leaf-v1-4-4e07e45bd766@clyso.com>
References: <20261220-ceph-fragtree-leaf-v1-0-4e07e45bd766@clyso.com>
In-Reply-To: <20261220-ceph-fragtree-leaf-v1-0-4e07e45bd766@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797761553; l=5356;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=HymEIXnN0s50JRbiHK4aWsTFIn4uOd/Bx8LLffgX3n8=;
 b=J2gm+IFdC9heHflrp7k0+NBVHz6H217dnoOtA3nVVjrJ/QC8zHZGmwsN1LPccEoC+PE4frZ+O
 ZSS+IUN/gbAAQgdo3CpmSo0vxOSN+9FcaSXIJROGO2PrkaB7x+/Eapq
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the fragtree of a directory changes, ceph_fill_fragtree() walks
the cached nodes in order and deletes a leaf unless it is a direct
child of the split handled just before it.  In an uneven tree that
split is often not the leaf's parent.  For "*^3 001*^3 100*^3 111*^3"
the leaves 010* and 011* come after split 001*, and 101* and 110*
after split 100*; all four are children of the root, yet every
rebuild deletes them.

These leaves are where ceph_fill_dirfrag() records the auth MDS of a
dirfrag that is delegated away from the directory's auth.  Once a
leaf is gone, __choose_mds() sends a request in that frag to the MDS
of one of the directory's caps instead, which forwards it when it is
not the frag's auth, until a reply for the same frag records the leaf
again.

Delete only stale split nodes while walking the new splits, and then
drop the leaves that are no longer leaves of the new tree, checked
with __ceph_choose_frag() against the whole tree.  Each check is one
walk of at most 24 levels now that the child of a split is computed
directly; without "ceph: compute the child frag directly in
__ceph_choose_frag()" each check costs up to 2^split_by steps per
level.  A split that is skipped, as invalid or on -ENOMEM, still
drops the leaves below it; the split count then differs and the next
reply rebuilds the tree.

Measured on a 7.4.0-rc2 VM (testing 52117d176e39), vstart cluster
with 3 active MDSs.  Same uneven tree as in "ceph: initialize
i_fragtree_nsplits when allocating an inode", with i_fragtree_nsplits
forced stale (0x5a5a) in both modules so that every reply rebuilds
the fragtree; three passes of stat on 1000 files from a fresh mount:

  +-----------------+----------------------------+
  |                 | forwarded/requests         |
  +-----------------+----------------------------+
  | without         | 437/1440 435/1438 436/1439 |
  | with this patch | 6/1009 5/1008 6/1009       |
  +-----------------+----------------------------+

A real fragtree change, without any injection: after a split of one
fragment of such a tree (testing vs. testing plus this series), 1000
lookups in the delegated fragments that the split did not touch are
forwarded 4 times (all four delegated leaves were lost) vs. 0 times.

Fixes: a4b7431f3943 ("ceph: keep leaf frag when updating fragtree")
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/inode.c | 46 +++++++++++++++++++++++++---------------------
 1 file changed, 25 insertions(+), 21 deletions(-)

diff --git a/fs/ceph/inode.c b/fs/ceph/inode.c
index ef9a357fac6c..c7cf9e117600 100644
--- a/fs/ceph/inode.c
+++ b/fs/ceph/inode.c
@@ -507,22 +507,13 @@ static int frag_tree_split_cmp(const void *l, const void *r)
 				 le32_to_cpu(rs->frag));
 }
 
-static bool is_frag_child(u32 f, struct ceph_inode_frag *frag)
-{
-	if (!frag)
-		return f == ceph_frag_make(0, 0);
-	if (ceph_frag_bits(f) != ceph_frag_bits(frag->frag) + frag->split_by)
-		return false;
-	return ceph_frag_contains_value(frag->frag, ceph_frag_value(f));
-}
-
 static int ceph_fill_fragtree(struct inode *inode,
 			      struct ceph_frag_tree_head *fragtree,
 			      struct ceph_mds_reply_dirfrag *dirinfo)
 {
 	struct ceph_client *cl = ceph_inode_to_client(inode);
 	struct ceph_inode_info *ci = ceph_inode(inode);
-	struct ceph_inode_frag *frag, *prev_frag = NULL;
+	struct ceph_inode_frag *frag;
 	struct rb_node *rb_node;
 	unsigned i, split_by, nsplits;
 	u32 id;
@@ -587,12 +578,10 @@ static int ceph_fill_fragtree(struct inode *inode,
 				break;
 			}
 			rb_node = rb_next(rb_node);
-			/* delete stale split/leaf node */
-			if (frag->split_by > 0 ||
-			    !is_frag_child(frag->frag, prev_frag)) {
+			/* delete stale split node */
+			if (frag->split_by > 0) {
 				rb_erase(&frag->node, &ci->i_fragtree);
-				if (frag->split_by > 0)
-					ci->i_fragtree_nsplits--;
+				ci->i_fragtree_nsplits--;
 				kfree(frag);
 			}
 			frag = NULL;
@@ -606,17 +595,32 @@ static int ceph_fill_fragtree(struct inode *inode,
 			ci->i_fragtree_nsplits++;
 		frag->split_by = split_by;
 		doutc(cl, " frag %x split by %d\n", frag->frag, frag->split_by);
-		prev_frag = frag;
 	}
 	while (rb_node) {
 		frag = rb_entry(rb_node, struct ceph_inode_frag, node);
 		rb_node = rb_next(rb_node);
-		/* delete stale split/leaf node */
-		if (frag->split_by > 0 ||
-		    !is_frag_child(frag->frag, prev_frag)) {
+		/* delete stale split node */
+		if (frag->split_by > 0) {
+			rb_erase(&frag->node, &ci->i_fragtree);
+			ci->i_fragtree_nsplits--;
+			kfree(frag);
+		}
+	}
+	/*
+	 * Delete the leaf nodes that are no longer leaves of the new
+	 * tree.  A leaf has to be checked against the whole tree, not
+	 * against the split handled just before it: in an uneven tree
+	 * the parent of a leaf is not always the previous split.
+	 */
+	rb_node = rb_first(&ci->i_fragtree);
+	while (rb_node) {
+		frag = rb_entry(rb_node, struct ceph_inode_frag, node);
+		rb_node = rb_next(rb_node);
+		if (frag->split_by > 0)
+			continue;
+		if (__ceph_choose_frag(ci, ceph_frag_value(frag->frag),
+				       NULL, NULL) != frag->frag) {
 			rb_erase(&frag->node, &ci->i_fragtree);
-			if (frag->split_by > 0)
-				ci->i_fragtree_nsplits--;
 			kfree(frag);
 		}
 	}

-- 
2.53.0

