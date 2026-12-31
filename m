From: Xiubo Li <xiubo.li@clyso.com>
Date: Thu, 31 Dec 2026 09:20:34 +0100
Subject: [PATCH 05/11] ceph: keep the writeback counters off read-mostly
 cache lines
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-ceph-scalability-v1-5-75fc86bb7c08@clyso.com>
References: <20261231-ceph-scalability-v1-0-75fc86bb7c08@clyso.com>
In-Reply-To: <20261231-ceph-scalability-v1-0-75fc86bb7c08@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798705239; l=2673;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=0eXDoRfOoEjQBFlzqODpwwD4CMktyImeU68JT019KYc=;
 b=b4u0mmvmnEhjehbUJog1eaq93po2gh6L+OGXFnRpbKCIhICUF22EODJxgbqAQL3GIMbudXs1m
 KP1xQBwRzkuBFkB7KIKwywyToQGR2VpWCisJurAykuwKALgOnrgQKHD
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

fsc->writeback_count changes for every request (and with fscache or
encryption every folio) under writeback, and sat right behind fsc->mdsc,
which nearly every operation reads.  mdsc->dirty_folios changes for every
folio that gets dirty or clean, and shared its line with mdsc->stopping,
the session array bounds and others that are read all the time.
quotarealms_count, which every write reads, follows it.

Give both a line of their own, and start a new one for quotarealms_count.
There is one fsc and one mdsc per mount, so the size does not matter.

Cached 4 KiB writes, one file per thread, 28 threads,
latency in us, median of 5 runs, release kernel, cluster of three OSDs
and one MDS in the same VM; "before" has the patches up to the
previous one:

                    kops/s    p50   p90   p95   p99 p99.9 p99.99    max
write, own   before   1910   15.0  15.6  16.1  20.7  22.8   60.9    392
             after    1994   14.8  16.0  16.6  20.7  22.8   59.9   1008

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/mds_client.h |  6 ++++--
 fs/ceph/super.h      | 10 +++++++---
 2 files changed, 11 insertions(+), 5 deletions(-)

diff --git a/fs/ceph/mds_client.h b/fs/ceph/mds_client.h
index af261a4b4a3e..ee9ed23246b6 100644
--- a/fs/ceph/mds_client.h
+++ b/fs/ceph/mds_client.h
@@ -509,10 +509,12 @@ struct ceph_mds_client {
 	atomic_t                stopping_blockers;
 	struct completion	stopping_waiter;
 
-	atomic64_t		dirty_folios;
+	/* changed for every folio that gets dirty or clean */
+	atomic64_t		dirty_folios ____cacheline_aligned_in_smp;
 	wait_queue_head_t	flush_end_wq;
 
-	atomic64_t		quotarealms_count; /* # realms with quota */
+	/* read by every write */
+	atomic64_t		quotarealms_count ____cacheline_aligned_in_smp;
 	/*
 	 * We keep a list of inodes we don't see in the mountpoint but that we
 	 * need to track quota realms.
diff --git a/fs/ceph/super.h b/fs/ceph/super.h
index 3eb052ac0423..f0890218b39b 100644
--- a/fs/ceph/super.h
+++ b/fs/ceph/super.h
@@ -166,9 +166,6 @@ struct ceph_fs_client {
 
 	struct ceph_mds_client *mdsc;
 
-	atomic_long_t writeback_count;
-	bool write_congested;
-
 	struct workqueue_struct *inode_wq;
 	struct workqueue_struct *cap_wq;
 
@@ -193,6 +190,13 @@ struct ceph_fs_client {
 #ifdef CONFIG_FS_ENCRYPTION
 	struct fscrypt_dummy_policy fsc_dummy_enc_policy;
 #endif
+
+	/*
+	 * Changed for every folio or request under writeback: keep them
+	 * off the lines of the members above, which every call reads.
+	 */
+	atomic_long_t writeback_count ____cacheline_aligned_in_smp;
+	bool write_congested;
 };
 
 /*

-- 
2.53.0

