From: Xiubo Li <xiubo.li@clyso.com>
Date: Thu, 31 Dec 2026 09:20:39 +0100
Subject: [PATCH 10/11] ceph: do not requeue an inode for the time it is
 already queued for
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-ceph-scalability-v1-10-75fc86bb7c08@clyso.com>
References: <20261231-ceph-scalability-v1-0-75fc86bb7c08@clyso.com>
In-Reply-To: <20261231-ceph-scalability-v1-0-75fc86bb7c08@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798705239; l=3414;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=R0uesMVNW833N5JwLds6OYb+iimTrlJkUKdGwbEvPqY=;
 b=T/axDnw6/Zkqe9ibMUsrOu5AHZVmSa6rpnxb9xm3abkm6exCpELgcnfCcUNtuGpZFFFYPmf0o
 5Xhsq5NGHERBpZ4ccgFRbdg0Hg6OWmVEIl2vDfi9SyN8Ybg2+4Ia8c5
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Every buffered write marks the caps dirty, and that moves the inode to
the end of mdsc->cap_delay_list under mdsc->cap_delay_lock, a lock of the
whole mount.

The time an inode is queued for is rounded to a full second, so nearly
all of these moves put it back with the time it had.  Leave it where it
is then.  An inode with CEPH_I_FLUSH or CEPH_I_DELAY_FIXED goes the old
way, and so do all if caps_wanted_delay_min is so close to
caps_wanted_delay_max that the inode could be on cap_idle_delay_list with
that time.

Cached 4 KiB writes, one file per thread, 28 threads,
latency in us, median of 5 runs, release kernel, cluster of three OSDs
and one MDS in the same VM; "before" has the patches up to the
previous one:

                    kops/s    p50   p90   p95   p99 p99.9 p99.99    max
write, own   before   2012   14.8  16.0  16.6  20.7  22.8   55.3    498
             after    7915   3.33  4.93  5.57  7.36  10.5   12.7    988

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/caps.c | 27 ++++++++++++++++++++++++---
 1 file changed, 24 insertions(+), 3 deletions(-)

diff --git a/fs/ceph/caps.c b/fs/ceph/caps.c
index c63f6689f38a..8676f7f69ff6 100644
--- a/fs/ceph/caps.c
+++ b/fs/ceph/caps.c
@@ -495,14 +495,19 @@ static void __insert_cap_node(struct ceph_inode_info *ci,
  * (re)set cap hold timeouts, which control the delayed release
  * of unused caps back to the MDS.  Should be called on cap use.
  */
+static unsigned long __cap_hold_max(struct ceph_mds_client *mdsc)
+{
+	struct ceph_mount_options *opt = mdsc->fsc->mount_options;
+
+	return round_jiffies(jiffies + opt->caps_wanted_delay_max * HZ);
+}
+
 static void __cap_set_timeouts(struct ceph_mds_client *mdsc,
 			       struct ceph_inode_info *ci)
 {
 	struct inode *inode = &ci->netfs.inode;
-	struct ceph_mount_options *opt = mdsc->fsc->mount_options;
 
-	ci->i_hold_caps_max = round_jiffies(jiffies +
-					    opt->caps_wanted_delay_max * HZ);
+	ci->i_hold_caps_max = __cap_hold_max(mdsc);
 	doutc(mdsc->fsc->client, "%p %llx.%llx %lu\n", inode,
 	      ceph_vinop(inode), ci->i_hold_caps_max - jiffies);
 }
@@ -520,11 +525,27 @@ static void __cap_set_timeouts(struct ceph_mds_client *mdsc,
 static void __cap_delay_requeue(struct ceph_mds_client *mdsc,
 				struct ceph_inode_info *ci)
 {
+	struct ceph_mount_options *opt = mdsc->fsc->mount_options;
 	struct inode *inode = &ci->netfs.inode;
 
 	doutc(mdsc->fsc->client, "%p %llx.%llx flags 0x%lx at %lu\n",
 	      inode, ceph_vinop(inode), ci->i_ceph_flags,
 	      ci->i_hold_caps_max);
+
+	/*
+	 * Every write comes here, but the time is rounded to a second: do
+	 * not take the lock of the whole mount to queue the inode again for
+	 * the time it has.  Only the works that go on to check its caps take
+	 * it off the list without i_ceph_lock, and they need that lock next,
+	 * so they see what the caller changed.  With delays that far apart, an
+	 * inode on cap_idle_delay_list never has that time.
+	 */
+	if (opt->caps_wanted_delay_max > opt->caps_wanted_delay_min + 1 &&
+	    !(ci->i_ceph_flags & (CEPH_I_FLUSH | CEPH_I_DELAY_FIXED)) &&
+	    !list_empty_careful(&ci->i_cap_delay_list) &&
+	    ci->i_hold_caps_max == __cap_hold_max(mdsc))
+		return;
+
 	if (!mdsc->stopping) {
 		spin_lock(&mdsc->cap_delay_lock);
 		if (!list_empty(&ci->i_cap_delay_list)) {

-- 
2.53.0

