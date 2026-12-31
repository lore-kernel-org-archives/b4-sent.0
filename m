From: Xiubo Li <xiubo.li@clyso.com>
Date: Thu, 31 Dec 2026 09:20:30 +0100
Subject: [PATCH 01/11] ceph: do not take i_ceph_lock to look at
 CEPH_I_ODIRECT
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-ceph-scalability-v1-1-75fc86bb7c08@clyso.com>
References: <20261231-ceph-scalability-v1-0-75fc86bb7c08@clyso.com>
In-Reply-To: <20261231-ceph-scalability-v1-0-75fc86bb7c08@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798705239; l=3809;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=06N11D/p39CB1ZxTnBuS+pXnEbFQ8MnTVevJjgxH+QY=;
 b=QbAhBazGHsWDv0K4CRWycYirQ6th8PXKmFPsC2bKZL7gKUb3Fen1H2+wY44pG/UyO5IzfrT4y
 YH8E3Sol4rqBscQT4TL+eY1soIyZeMtlJEy9oJ7ESJEYkoj1YU8z9gE
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ceph_start_io_read() and ceph_start_io_direct() take i_ceph_lock just to
read CEPH_I_ODIRECT, on every read and every direct I/O.  All readers of
one file pass the lock around for it, on top of the two times they take
it to get and put their cap references.

The bit only changes in ceph_block_o_direct() and ceph_block_buffered(),
with i_rwsem held exclusively, and everybody who looks at it holds
i_rwsem at least shared.  So i_rwsem alone keeps it stable and orders the
accesses, and as i_ceph_flags is only changed with atomic bitops, the
other bits do not need the lock either.  Drop the lock and the barriers
in all four places.

Cached and direct 4 KiB reads, 28 threads,
latency in us, median of 5 runs, release kernel, cluster of three OSDs
and one MDS in the same VM; "before" has the patches up to the
previous one:

                    kops/s    p50   p90   p95   p99 p99.9 p99.99    max
read, shared before    748   34.8  49.7  58.4  63.5  68.6    113    344
             after     885   31.2  45.6  47.1  50.2  53.8   90.1    302
read, own    before  18697   1.47  1.55  1.58  1.66  9.34   10.6    351
             after   18854   1.46  1.54  1.57  1.68  9.34   10.6    402
direct read  before   62.5    422   631   696   860  1262  23593  23692
             after    62.1    422   631   696   860  1245  24117  24273

"shared" is one file for all threads, "own" and the direct reads are of
one file per thread.  Only the first one changes by more than the runs
differ among themselves.

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/io.c | 28 ++++------------------------
 1 file changed, 4 insertions(+), 24 deletions(-)

diff --git a/fs/ceph/io.c b/fs/ceph/io.c
index 2d10f49c93a9..4b3e57804376 100644
--- a/fs/ceph/io.c
+++ b/fs/ceph/io.c
@@ -25,16 +25,10 @@ static void ceph_block_o_direct(struct ceph_inode_info *ci, struct inode *inode)
 
 	lockdep_assert_held_write(&inode->i_rwsem);
 
-	spin_lock(&ci->i_ceph_lock);
-	/* ensure that bit state is consistent */
-	smp_mb__before_atomic();
+	/* only changes with i_rwsem held exclusively */
 	is_odirect = READ_ONCE(ci->i_ceph_flags) & CEPH_I_ODIRECT;
-	if (is_odirect) {
+	if (is_odirect)
 		clear_bit(CEPH_I_ODIRECT_BIT, &ci->i_ceph_flags);
-		/* ensure modified bit is visible */
-		smp_mb__after_atomic();
-	}
-	spin_unlock(&ci->i_ceph_lock);
 
 	if (is_odirect)
 		inode_dio_wait(inode);
@@ -67,11 +61,7 @@ int ceph_start_io_read(struct inode *inode)
 	if (err)
 		return err;
 
-	spin_lock(&ci->i_ceph_lock);
-	/* ensure that bit state is consistent */
-	smp_mb__before_atomic();
 	is_odirect = READ_ONCE(ci->i_ceph_flags) & CEPH_I_ODIRECT;
-	spin_unlock(&ci->i_ceph_lock);
 	if (!is_odirect)
 		return 0;
 	up_read(&inode->i_rwsem);
@@ -135,16 +125,10 @@ static void ceph_block_buffered(struct ceph_inode_info *ci, struct inode *inode)
 
 	lockdep_assert_held_write(&inode->i_rwsem);
 
-	spin_lock(&ci->i_ceph_lock);
-	/* ensure that bit state is consistent */
-	smp_mb__before_atomic();
+	/* only changes with i_rwsem held exclusively */
 	is_odirect = READ_ONCE(ci->i_ceph_flags) & CEPH_I_ODIRECT;
-	if (!is_odirect) {
+	if (!is_odirect)
 		set_bit(CEPH_I_ODIRECT_BIT, &ci->i_ceph_flags);
-		/* ensure modified bit is visible */
-		smp_mb__after_atomic();
-	}
-	spin_unlock(&ci->i_ceph_lock);
 
 	if (!is_odirect) {
 		/* FIXME: unmap_mapping_range? */
@@ -179,11 +163,7 @@ int ceph_start_io_direct(struct inode *inode)
 	if (err)
 		return err;
 
-	spin_lock(&ci->i_ceph_lock);
-	/* ensure that bit state is consistent */
-	smp_mb__before_atomic();
 	is_odirect = READ_ONCE(ci->i_ceph_flags) & CEPH_I_ODIRECT;
-	spin_unlock(&ci->i_ceph_lock);
 	if (is_odirect)
 		return 0;
 	up_read(&inode->i_rwsem);

-- 
2.53.0

