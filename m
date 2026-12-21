From: Daejun Park <daejun7.park@samsung.com>
Date: Mon, 21 Dec 2026 15:51:32 +0900
Subject: [PATCH v4 1/2] xfs: don't requeue inodegc work that is about to
 run
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-xfs-fsync-flush-seq-v4-1-15a31f3d54ba@samsung.com>
References: <20261221-xfs-fsync-flush-seq-v4-0-15a31f3d54ba@samsung.com>
In-Reply-To: <20261221-xfs-fsync-flush-seq-v4-0-15a31f3d54ba@samsung.com>
To: Carlos Maiolino <cem@kernel.org>, linux-xfs@vger.kernel.org
Cc: Christoph Hellwig <hch@lst.de>, Dave Chinner <dgc@kernel.org>, 
 "Darrick J. Wong" <djwong@kernel.org>, Brian Foster <bfoster@redhat.com>, 
 Amir Goldstein <amir73il@gmail.com>, 
 Pankaj Raghav <pankaj.raghav@linux.dev>, linux-kernel@vger.kernel.org, 
 pdaejun@gmail.com, stable@vger.kernel.org, 
 Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797835891; l=3920;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=hMyPdrYHw3Ml9gSScMlH69+qHCEB750GzjsTQzPymhY=;
 b=4xLE0+O3GLtax6QHtopAtPw+VlUuqR/u1Y9yiI6mvxSiKdHMSHNbO2hB17R116JrKyZK2vHRR
 LY9LELJHoikA82Fc3iQkB2XX5xBSROn1+IC7YS7TPcxrYpI0T/ojVtp
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A task that finds more than 256 inodes queued for inactivation on its
CPU flushes the inodegc work. The next task that queues an inode there
requeues that work with mod_delayed_work_on(), and the flush completes
before the worker has run. The queue grows without a limit, and unlink()
can sleep for more than ten seconds. xfs_inodegc_flush() can also return
early when another task queues an inode.

Leave the work alone when it is already queued to run now.

The worst case for this is a small log: dbench -t 30 on an 80 GiB file
system with a 64 MiB log and 8 vCPUs. Mean throughput and median max
latency of 6 boots, without and with this patch:

  clients  MB/s          max latency
      512  4208 -> 4414   0.33 s -> 0.42 s
     1024  4300 -> 4284  13.68 s -> 0.38 s

Fixes: 7cf2b0f9611b ("xfs: bound maximum wait time for inodegc work")
Cc: <stable@vger.kernel.org> # v5.19
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
 fs/xfs/xfs_icache.c | 45 +++++++++++++++++++++++++++++++++++++--------
 1 file changed, 37 insertions(+), 8 deletions(-)

diff --git a/fs/xfs/xfs_icache.c b/fs/xfs/xfs_icache.c
index de8be344e98..f99c00b6400 100644
--- a/fs/xfs/xfs_icache.c
+++ b/fs/xfs/xfs_icache.c
@@ -447,7 +447,29 @@ xfs_iget_check_free_state(
 	return 0;
 }
 
-/* Make all pending inactivation work start immediately. */
+/*
+ * Schedule the inactivation worker of @gc on @cpu after @delay jiffies. Leave
+ * work alone that is pending without a timer, because requeueing it completes
+ * the flushes that wait for it before the worker has run. Its pending state is
+ * cleared before the worker takes the list, so the worker sees all inodes that
+ * were added before this call.
+ */
+static void
+xfs_inodegc_schedule(
+	struct xfs_inodegc	*gc,
+	int			cpu,
+	unsigned long		delay)
+{
+	if (delayed_work_pending(&gc->work) && !timer_pending(&gc->work.timer))
+		return;
+	mod_delayed_work_on(cpu, gc->mp->m_inodegc_wq, &gc->work, delay);
+}
+
+/*
+ * Make all pending inactivation work start immediately. This also requeues work
+ * that xfs_inodegc_schedule() leaves alone. That work may not be on the
+ * workqueue yet, and flush_workqueue() would miss it.
+ */
 static bool
 xfs_inodegc_queue_all(
 	struct xfs_mount	*mp)
@@ -611,8 +633,7 @@ xfs_iget_cache_hit(
 	 * Do not wait for the workers, because the caller could hold an AGI
 	 * buffer lock.  We're just going to sleep in a loop anyway.
 	 */
-	if (xfs_is_inodegc_enabled(mp))
-		xfs_inodegc_queue_all(mp);
+	xfs_inodegc_push(mp);
 	return -EAGAIN;
 }
 
@@ -2004,10 +2025,18 @@ void
 xfs_inodegc_push(
 	struct xfs_mount	*mp)
 {
+	struct xfs_inodegc	*gc;
+	int			cpu;
+
 	if (!xfs_is_inodegc_enabled(mp))
 		return;
 	trace_xfs_inodegc_push(mp, __return_address);
-	xfs_inodegc_queue_all(mp);
+
+	for_each_cpu(cpu, &mp->m_inodegc_cpumask) {
+		gc = per_cpu_ptr(mp->m_inodegc, cpu);
+		if (!llist_empty(&gc->list))
+			xfs_inodegc_schedule(gc, cpu, 0);
+	}
 }
 
 /*
@@ -2018,7 +2047,8 @@ int
 xfs_inodegc_flush(
 	struct xfs_mount	*mp)
 {
-	xfs_inodegc_push(mp);
+	if (xfs_is_inodegc_enabled(mp))
+		xfs_inodegc_queue_all(mp);
 	trace_xfs_inodegc_flush(mp, __return_address);
 	return xfs_inodegc_wait_all(mp);
 }
@@ -2215,8 +2245,7 @@ xfs_inodegc_queue(
 		queue_delay = 0;
 
 	trace_xfs_inodegc_queue(mp, __return_address);
-	mod_delayed_work_on(current_cpu(), mp->m_inodegc_wq, &gc->work,
-			queue_delay);
+	xfs_inodegc_schedule(gc, cpu_nr, queue_delay);
 	put_cpu();
 
 	if (xfs_inodegc_want_flush_work(ip, items, shrinker_hits)) {
@@ -2315,7 +2344,7 @@ xfs_inodegc_shrinker_scan(
 			unsigned int	h = READ_ONCE(gc->shrinker_hits);
 
 			WRITE_ONCE(gc->shrinker_hits, h + 1);
-			mod_delayed_work_on(cpu, mp->m_inodegc_wq, &gc->work, 0);
+			xfs_inodegc_schedule(gc, cpu, 0);
 			no_items = false;
 		}
 	}

-- 
2.43.0

