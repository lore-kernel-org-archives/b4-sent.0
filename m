From: Xiubo Li <xiubo.li@clyso.com>
Date: Sun, 20 Dec 2026 11:12:32 +0100
Subject: [PATCH 6/6] ceph: check every split before keeping the cached
 fragtree
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-ceph-fragtree-leaf-v1-6-4e07e45bd766@clyso.com>
References: <20261220-ceph-fragtree-leaf-v1-0-4e07e45bd766@clyso.com>
In-Reply-To: <20261220-ceph-fragtree-leaf-v1-0-4e07e45bd766@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797761553; l=3900;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=ilE1uqa1MpWPNlEnp4P5HFynEGPLknEG7VYxyk0F+JA=;
 b=1xrcXCnnoVq1szS8iVPMOyIRYQanU3WL+wbXKkPTtE8X5xpdeNS3/QfpFif5RfKtbMoAnpzq0
 ULRNJsgDxP3DxXQzFvTLd2aiY0pzX/RU5OB5crrCqRfZnKoM1W7s70Z
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ceph_fill_fragtree() keeps the cached fragtree when the reply carries
the same number of splits and one split picked at random is cached.
The same number of splits does not mean the same tree: when a
fragment is merged and another one split, the check misses the change
with the probability of picking a split the two trees share, and when
a fragment is merged and split again by another width, the split ids
stay the same and the check never sees the change, as it does not
look at split_by.  A cached leaf node with the id of a new split, a
reply split by 0 or the same split listed twice pass the check too.

The stale tree then stays until a reply carries a dirfrag that the
cached tree does not map to itself.  A reply without a dirfrag, such
as the getattr of the directory, never fixes it.

Compare the split nodes of the cached tree in order with the reply's
splits, by id and split_by.  The MDS sends the splits sorted, as
fragtree_t keeps them in a map ordered by value and then depth, like
ceph_frag_compare() and the rbtree; a reply in another order is
rebuilt, which sorts it.  This walks the cached tree once per reply
that carries the directory inode, instead of one lookup.  The tree
holds the splits and the leaves with delegation info only; a userspace
loop over the same rbtree code (tools/lib/rbtree.c, -O2, warm cache)
takes per walk:

  leaves  splits  walk
       8       1  54 ns
      64       9  470 ns
    1000     340  6.0 us

Tested with a vstart cluster and the MDS splitting and merging a
directory between getattrs of a kernel client, counting the getattrs
until the fragtree is rebuilt:
- "*^1 0*^1" to "*^1 0*^2" (same split ids, other width): never in 20
  getattrs before, at the first one after.
- "*^1 0*^1" to "*^1 1*^1" (one merged, another split), 10 rounds:
  1,1,2,1,2,1,1,5,2,1 getattrs before, always 1 after.
- A reply rewritten to list the root split twice instead of "0*^1":
  0 rebuilds in 8 replies before, every reply rebuilds after.

Fixes: 3e7fbe9cebfd ("ceph: introduce ceph_fill_fragtree()")
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/inode.c | 28 ++++++++++++++++++++++++----
 1 file changed, 24 insertions(+), 4 deletions(-)

diff --git a/fs/ceph/inode.c b/fs/ceph/inode.c
index e2cedce01519..bac964f5bac8 100644
--- a/fs/ceph/inode.c
+++ b/fs/ceph/inode.c
@@ -11,7 +11,6 @@
 #include <linux/vmalloc.h>
 #include <linux/xattr.h>
 #include <linux/posix_acl.h>
-#include <linux/random.h>
 #include <linux/sort.h>
 #include <linux/iversion.h>
 #include <linux/fscrypt.h>
@@ -524,9 +523,30 @@ static int ceph_fill_fragtree(struct inode *inode,
 	if (nsplits != ci->i_fragtree_nsplits) {
 		update = true;
 	} else if (nsplits) {
-		i = get_random_u32_below(nsplits);
-		id = le32_to_cpu(fragtree->splits[i].frag);
-		if (!__ceph_find_frag(ci, id))
+		/*
+		 * The same number of splits does not mean the same tree:
+		 * a fragment may have been merged and another one split,
+		 * or a fragment merged and split again by another width.
+		 * Compare the cached splits with the reply's in order, by
+		 * id and width; a split by 0 or a duplicate in the reply
+		 * then never matches.  The MDS sends the splits sorted, a
+		 * reply in another order is rebuilt, which sorts them.
+		 */
+		i = 0;
+		for (rb_node = rb_first(&ci->i_fragtree); rb_node;
+		     rb_node = rb_next(rb_node)) {
+			frag = rb_entry(rb_node, struct ceph_inode_frag, node);
+			if (frag->split_by == 0)
+				continue;
+			if (i == nsplits ||
+			    frag->frag != le32_to_cpu(fragtree->splits[i].frag) ||
+			    frag->split_by != le32_to_cpu(fragtree->splits[i].by)) {
+				update = true;
+				break;
+			}
+			i++;
+		}
+		if (i != nsplits)
 			update = true;
 	} else if (!RB_EMPTY_ROOT(&ci->i_fragtree)) {
 		rb_node = rb_first(&ci->i_fragtree);

-- 
2.53.0

