From: Xiubo Li <xiubo.li@clyso.com>
Date: Sun, 20 Dec 2026 11:12:28 +0100
Subject: [PATCH 2/6] ceph: reject fragtree splits whose width wraps the
 depth check
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-ceph-fragtree-leaf-v1-2-4e07e45bd766@clyso.com>
References: <20261220-ceph-fragtree-leaf-v1-0-4e07e45bd766@clyso.com>
In-Reply-To: <20261220-ceph-fragtree-leaf-v1-0-4e07e45bd766@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797761553; l=2374;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=Kceufny2IYrOH34Uvhk8AHGQXLvo+8FX9sMYo/wfWA4=;
 b=8UqpYPdEco19LHFJhgdtUWtn3AE5ERX+DmlVGXBTqU0aW7rsnpkkjQxamTjnX5LtW05q6Nhge
 gwjwnP13I28Dztkab8/CyBXXGAoKDu+myeu8QiOoAI+PkywC24Jmo6f
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ceph_fill_fragtree() checks a split from the MDS with
"ceph_frag_bits(id) + split_by > 24".  Both are unsigned, so a split
by 0xffffffff of a frag of depth 1 adds up to 0 and is accepted.  It
is stored in the int split_by of the node as -1, and walking the tree
through it never ends: __ceph_choose_frag() goes from the frag to a
"child" of depth 0, the root, and from the root back to the frag,
under i_fragtree_mutex, from the reply handler and from every request
in that directory.

A split whose id has value bits below its depth is accepted too, and
is never reached by __ceph_choose_frag(), which only looks up the
canonical id of each frag.

Check split_by on its own before adding it to the depth, and reject an
id that is not canonical.  A real MDS sends neither: frag_t::split()
asserts nb > 0 and frags are always made canonical.

Tested with a kernel client whose reply handler rewrites the split of
"0*" to a split by 0xffffffff: the getattr never returns and a
ceph-msgr kworker spins at ~97% CPU for over 12 minutes, until the VM
is reset.  With this patch the split is reported as invalid, the
getattr returns and lookups in the directory keep working.

Fixes: 1b1bc16d66a7 ("ceph: improve fragtree change detection")
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/inode.c | 11 ++++++++++-
 1 file changed, 10 insertions(+), 1 deletion(-)

diff --git a/fs/ceph/inode.c b/fs/ceph/inode.c
index a81598a7f76e..02679ae841cb 100644
--- a/fs/ceph/inode.c
+++ b/fs/ceph/inode.c
@@ -566,7 +566,16 @@ static int ceph_fill_fragtree(struct inode *inode,
 	for (i = 0; i < nsplits; i++) {
 		id = le32_to_cpu(fragtree->splits[i].frag);
 		split_by = le32_to_cpu(fragtree->splits[i].by);
-		if (split_by == 0 || ceph_frag_bits(id) + split_by > 24) {
+		/*
+		 * split_by is unsigned: check it on its own first, or a
+		 * huge value wraps the sum below.  A split whose id has
+		 * value bits below its depth would never be reached by
+		 * __ceph_choose_frag().
+		 */
+		if (split_by == 0 || split_by > 24 ||
+		    ceph_frag_bits(id) + split_by > 24 ||
+		    id != ceph_frag_make(ceph_frag_bits(id),
+					 ceph_frag_value(id))) {
 			pr_err_client(cl, "%p %llx.%llx invalid split %d/%u, "
 			       "frag %x split by %d\n", inode,
 			       ceph_vinop(inode), i, nsplits, id, split_by);

-- 
2.53.0

