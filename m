From: Xiubo Li <xiubo.li@clyso.com>
Date: Sun, 20 Dec 2026 11:12:27 +0100
Subject: [PATCH 1/6] ceph: initialize i_fragtree_nsplits when allocating an
 inode
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-ceph-fragtree-leaf-v1-1-4e07e45bd766@clyso.com>
References: <20261220-ceph-fragtree-leaf-v1-0-4e07e45bd766@clyso.com>
In-Reply-To: <20261220-ceph-fragtree-leaf-v1-0-4e07e45bd766@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797761553; l=2374;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=LWrtXiH8zBaSdpCrh58SkvH11L2H/zEXt5awD03U8yA=;
 b=EmwlDf5OYaRuZ5mK76hy6jiweuQ8zhk/pxatnTy2a1jUBGFKmPKLSQR6hfHFUZBkZTiimVJ/n
 vwHtUlDxMTlAgF7vEQy972dyg/y+Z9Ru9hqCR7P8RNVDfjb2pgMB8hU
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ceph_alloc_inode() sets up i_fragtree but never i_fragtree_nsplits.
The slab constructor does not clear it either, and the field is only
zeroed in ceph_evict_inode().  An inode allocated from a fresh slab
page, without init_on_alloc, can therefore start with a stale non-zero
count.

ceph_fill_fragtree() compares the number of splits in each reply with
i_fragtree_nsplits to decide whether to rebuild the cached fragtree.
The rebuild adjusts the count relative to its current value, so a
stale count never matches again, and every reply that carries the
directory inode rebuilds the fragtree.  Each rebuild can drop the
leaves that record which MDS is auth for a delegated dirfrag, and the
next lookup in such a frag goes to the directory's auth MDS and is
forwarded.

Measured on a 7.4.0-rc2 VM (testing 52117d176e39) against a vstart
cluster with 3 active MDSs: a directory pinned with
ceph.dir.pin.fragtree is split by 3, then each fragment the first MDS
holds is split by 3 again; 1000 files in it are stat'ed from a fresh
mount, three times, with dynamic debug on for ceph_fill_fragtree().
To make the stale count certain, "without" sets
i_fragtree_nsplits to 0x5a5a in ceph_alloc_inode(); "with" is this
patch alone:

  +---------+---------------------+----------------------+
  |         | forwarded/requests  | ceph_fill_fragtree() |
  |         | pass 1, 2, 3        | dout lines per pass  |
  +---------+---------------------+----------------------+
  | without | 437/1440 435/1438   | 1846                 |
  |         | 436/1439            |                      |
  | with    | 6/1009 5/1008       | 4                    |
  |         | 6/1009              |                      |
  +---------+---------------------+----------------------+

Fixes: 1b1bc16d66a7 ("ceph: improve fragtree change detection")
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/inode.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/fs/ceph/inode.c b/fs/ceph/inode.c
index ab5d556dc3f8..a81598a7f76e 100644
--- a/fs/ceph/inode.c
+++ b/fs/ceph/inode.c
@@ -660,6 +660,7 @@ struct inode *ceph_alloc_inode(struct super_block *sb)
 	RCU_INIT_POINTER(ci->i_layout.pool_ns, NULL);
 
 	ci->i_fragtree = RB_ROOT;
+	ci->i_fragtree_nsplits = 0;
 	mutex_init(&ci->i_fragtree_mutex);
 
 	ci->i_xattrs.blob = NULL;

-- 
2.53.0

