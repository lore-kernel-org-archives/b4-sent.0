From: Xiubo Li <xiubo.li@clyso.com>
Date: Sun, 20 Dec 2026 11:12:29 +0100
Subject: [PATCH 3/6] ceph: compute the child frag directly in
 __ceph_choose_frag()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-ceph-fragtree-leaf-v1-3-4e07e45bd766@clyso.com>
References: <20261220-ceph-fragtree-leaf-v1-0-4e07e45bd766@clyso.com>
In-Reply-To: <20261220-ceph-fragtree-leaf-v1-0-4e07e45bd766@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797761553; l=2372;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=oUM+/n7nI1Zt4yOyDBpux5kP/XJokyR42YDJZimw7ko=;
 b=jdtuk1K5OydSXznHoFt/MtYd59CnZhwo6lUcGe81/IHh7ueDwWoRMTc/1h8Ol6rRnEZ/qs1KY
 vFFvYRvYtNPBieBLDiY2NgCYBk8vmTESd9VWYlsVuHgIz7qp2cbUSx8
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

__ceph_choose_frag() finds the child of a split that contains a value
by trying every child in turn, 1 << split_by of them.
ceph_fill_fragtree() accepts any split with bits + split_by <= 24, so
an MDS that sends a split by 24 makes every walk through it try up to
16M children under i_fragtree_mutex.  The walk runs for every request
in the directory, and keeping the delegated leaves when the fragtree is
rebuilt will walk the tree once per cached leaf.

Split nodes are only added with bits + split_by <= 24, and the value
lies inside the split frag, so the child is the value masked to the
new depth: ceph_frag_make(bits + split_by, v).  Use that.

Checked in userspace against the old loop: 491100 random (bits,
split_by, value) cases over every depth and split width give the same
child; walking the rightmost child of a root split by 24 takes 24 ms
with the loop and well under 1 us without it.

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/inode.c | 23 +++++++++--------------
 1 file changed, 9 insertions(+), 14 deletions(-)

diff --git a/fs/ceph/inode.c b/fs/ceph/inode.c
index 02679ae841cb..ef9a357fac6c 100644
--- a/fs/ceph/inode.c
+++ b/fs/ceph/inode.c
@@ -384,8 +384,6 @@ static u32 __ceph_choose_frag(struct ceph_inode_info *ci, u32 v,
 	struct ceph_client *cl = ceph_inode_to_client(&ci->netfs.inode);
 	u32 t = ceph_frag_make(0, 0);
 	struct ceph_inode_frag *frag;
-	unsigned nway, i;
-	u32 n;
 
 	if (found)
 		*found = 0;
@@ -403,18 +401,15 @@ static u32 __ceph_choose_frag(struct ceph_inode_info *ci, u32 v,
 			break;
 		}
 
-		/* choose child */
-		nway = 1 << frag->split_by;
-		doutc(cl, "frag(%x) %x splits by %d (%d ways)\n", v, t,
-		      frag->split_by, nway);
-		for (i = 0; i < nway; i++) {
-			n = ceph_frag_make_child(t, frag->split_by, i);
-			if (ceph_frag_contains_value(n, v)) {
-				t = n;
-				break;
-			}
-		}
-		BUG_ON(i == nway);
+		/*
+		 * Choose the child that contains @v.  Split nodes are
+		 * only added with bits + split_by <= 24, so the child is
+		 * @v masked to the new depth; do not try every child, a
+		 * split by 24 has 16M of them.
+		 */
+		doutc(cl, "frag(%x) %x splits by %d\n", v, t,
+		      frag->split_by);
+		t = ceph_frag_make(ceph_frag_bits(t) + frag->split_by, v);
 	}
 	doutc(cl, "frag(%x) = %x\n", v, t);
 

-- 
2.53.0

