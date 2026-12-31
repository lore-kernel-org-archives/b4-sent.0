From: Xiubo Li <xiubo.li@clyso.com>
Date: Thu, 31 Dec 2026 09:20:33 +0100
Subject: [PATCH 04/11] ceph: accumulate the I/O metrics per CPU
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-ceph-scalability-v1-4-75fc86bb7c08@clyso.com>
References: <20261231-ceph-scalability-v1-0-75fc86bb7c08@clyso.com>
In-Reply-To: <20261231-ceph-scalability-v1-0-75fc86bb7c08@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798705239; l=14212;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=fTBk25YHTb4VDwRFDEakwqMrP8lTG9uwdQLSfV67NWY=;
 b=/pCzzsK8csEjuHypZ5YyKnuG2TjyZcya6uzwcCpV80sKq3BHK1mwtcL66XZbfGV7K9/OqCVi/
 xK84aHb3LVJCqDbIbeOGoH6ksRJM63SkrXecf0fVJy/YkZ+cMWn51Ob
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Every OSD read, write and copy and every MDS request ends with
ceph_update_metrics(), which takes one spinlock per type of I/O for the
whole mount and does a division under it.  The read metrics also start
in the cache line that holds the per-CPU pointer of i_caps_hit, so that
each completed read took that line from all the CPUs that check caps.

Give each CPU its own set, and add them up in ceph_metric_sum() when the
metrics are sent or shown in debugfs.  The mean of the sum is exact, and
the squared differences are combined with the usual formula for two sets
of samples, so the MDS and debugfs get the same values as before, up to
the rounding of the running mean.  In a model of that code with 20000
random sets of samples the standard deviation differs from the one of a
single set by at most 0.07%.  The sender now also reads each set under
its lock.

For direct 4 KiB reads with 28 threads no gain was measured: 65 kops/s
before and 60 after, with single runs from 60 to 67 and from 58 to 63.
The OSDs are the limit there, and the unpatched code alone gives 57 to 66
in another set of 8 runs.

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/debugfs.c |  30 ++++++-------
 fs/ceph/metric.c  | 130 +++++++++++++++++++++++++++++++++++++++++-------------
 fs/ceph/metric.h  |  20 ++++++---
 3 files changed, 126 insertions(+), 54 deletions(-)

diff --git a/fs/ceph/debugfs.c b/fs/ceph/debugfs.c
index 23a5e9078bd9..319baa0f5257 100644
--- a/fs/ceph/debugfs.c
+++ b/fs/ceph/debugfs.c
@@ -215,7 +215,7 @@ static int metrics_latency_show(struct seq_file *s, void *p)
 {
 	struct ceph_fs_client *fsc = s->private;
 	struct ceph_client_metric *cm = &fsc->mdsc->metric;
-	struct ceph_metric *m;
+	struct ceph_metric m;
 	s64 total, avg, min, max, sq;
 	int i;
 
@@ -223,14 +223,12 @@ static int metrics_latency_show(struct seq_file *s, void *p)
 	seq_printf(s, "-----------------------------------------------------------------------------------\n");
 
 	for (i = 0; i < METRIC_MAX; i++) {
-		m = &cm->metric[i];
-		spin_lock(&m->lock);
-		total = m->total;
-		avg = m->latency_avg;
-		min = m->latency_min;
-		max = m->latency_max;
-		sq = m->latency_sq_sum;
-		spin_unlock(&m->lock);
+		ceph_metric_sum(cm, i, &m);
+		total = m.total;
+		avg = m.latency_avg;
+		min = m.latency_min;
+		max = m.latency_max;
+		sq = m.latency_sq_sum;
 		CEPH_LAT_METRIC_SHOW(metric_str[i], total, avg, min, max, sq);
 	}
 
@@ -241,7 +239,7 @@ static int metrics_size_show(struct seq_file *s, void *p)
 {
 	struct ceph_fs_client *fsc = s->private;
 	struct ceph_client_metric *cm = &fsc->mdsc->metric;
-	struct ceph_metric *m;
+	struct ceph_metric m;
 	s64 total;
 	u64 sum, avg, min, max;
 	int i;
@@ -253,14 +251,12 @@ static int metrics_size_show(struct seq_file *s, void *p)
 		/* skip 'metadata' as it doesn't use the size metric */
 		if (i == METRIC_METADATA)
 			continue;
-		m = &cm->metric[i];
-		spin_lock(&m->lock);
-		total = m->total;
-		sum = m->size_sum;
+		ceph_metric_sum(cm, i, &m);
+		total = m.total;
+		sum = m.size_sum;
 		avg = total > 0 ? DIV64_U64_ROUND_CLOSEST(sum, total) : 0;
-		min = m->size_min;
-		max = m->size_max;
-		spin_unlock(&m->lock);
+		min = m.size_min;
+		max = m.size_max;
 		CEPH_SZ_METRIC_SHOW(metric_str[i], total, avg, min, max, sum);
 	}
 
diff --git a/fs/ceph/metric.c b/fs/ceph/metric.c
index 5eb83a9b079a..13a785ca07dd 100644
--- a/fs/ceph/metric.c
+++ b/fs/ceph/metric.c
@@ -103,6 +103,7 @@ static bool ceph_mdsc_send_metrics(struct ceph_mds_client *mdsc,
 	struct ceph_read_io_size *rsize;
 	struct ceph_write_io_size *wsize;
 	struct ceph_client_metric *m = &mdsc->metric;
+	struct ceph_metric rd, wr, md;
 	struct ceph_subvol_metric_snapshot *subvols = NULL;
 	u64 nr_caps = percpu_counter_sum_positive(&m->total_caps);
 	u32 header_len = sizeof(struct ceph_metric_header);
@@ -162,6 +163,10 @@ static bool ceph_mdsc_send_metrics(struct ceph_mds_client *mdsc,
 		return false;
 	}
 
+	ceph_metric_sum(m, METRIC_READ, &rd);
+	ceph_metric_sum(m, METRIC_WRITE, &wr);
+	ceph_metric_sum(m, METRIC_METADATA, &md);
+
 	head = msg->front.iov_base;
 
 	/* encode the cap metric */
@@ -181,11 +186,11 @@ static bool ceph_mdsc_send_metrics(struct ceph_mds_client *mdsc,
 	read->header.ver = 2;
 	read->header.compat = 1;
 	read->header.data_len = cpu_to_le32(sizeof(*read) - header_len);
-	sum = m->metric[METRIC_READ].latency_sum;
+	sum = rd.latency_sum;
 	ktime_to_ceph_timespec(&read->lat, sum);
-	ktime_to_ceph_timespec(&read->avg, m->metric[METRIC_READ].latency_avg);
-	read->sq_sum = cpu_to_le64(m->metric[METRIC_READ].latency_sq_sum);
-	read->count = cpu_to_le64(m->metric[METRIC_READ].total);
+	ktime_to_ceph_timespec(&read->avg, rd.latency_avg);
+	read->sq_sum = cpu_to_le64(rd.latency_sq_sum);
+	read->count = cpu_to_le64(rd.total);
 	items++;
 
 	/* encode the write latency metric */
@@ -194,11 +199,11 @@ static bool ceph_mdsc_send_metrics(struct ceph_mds_client *mdsc,
 	write->header.ver = 2;
 	write->header.compat = 1;
 	write->header.data_len = cpu_to_le32(sizeof(*write) - header_len);
-	sum = m->metric[METRIC_WRITE].latency_sum;
+	sum = wr.latency_sum;
 	ktime_to_ceph_timespec(&write->lat, sum);
-	ktime_to_ceph_timespec(&write->avg, m->metric[METRIC_WRITE].latency_avg);
-	write->sq_sum = cpu_to_le64(m->metric[METRIC_WRITE].latency_sq_sum);
-	write->count = cpu_to_le64(m->metric[METRIC_WRITE].total);
+	ktime_to_ceph_timespec(&write->avg, wr.latency_avg);
+	write->sq_sum = cpu_to_le64(wr.latency_sq_sum);
+	write->count = cpu_to_le64(wr.total);
 	items++;
 
 	/* encode the metadata latency metric */
@@ -207,11 +212,11 @@ static bool ceph_mdsc_send_metrics(struct ceph_mds_client *mdsc,
 	meta->header.ver = 2;
 	meta->header.compat = 1;
 	meta->header.data_len = cpu_to_le32(sizeof(*meta) - header_len);
-	sum = m->metric[METRIC_METADATA].latency_sum;
+	sum = md.latency_sum;
 	ktime_to_ceph_timespec(&meta->lat, sum);
-	ktime_to_ceph_timespec(&meta->avg, m->metric[METRIC_METADATA].latency_avg);
-	meta->sq_sum = cpu_to_le64(m->metric[METRIC_METADATA].latency_sq_sum);
-	meta->count = cpu_to_le64(m->metric[METRIC_METADATA].total);
+	ktime_to_ceph_timespec(&meta->avg, md.latency_avg);
+	meta->sq_sum = cpu_to_le64(md.latency_sq_sum);
+	meta->count = cpu_to_le64(md.total);
 	items++;
 
 	/* encode the dentry lease metric */
@@ -263,8 +268,8 @@ static bool ceph_mdsc_send_metrics(struct ceph_mds_client *mdsc,
 	rsize->header.ver = 1;
 	rsize->header.compat = 1;
 	rsize->header.data_len = cpu_to_le32(sizeof(*rsize) - header_len);
-	rsize->total_ops = cpu_to_le64(m->metric[METRIC_READ].total);
-	rsize->total_size = cpu_to_le64(m->metric[METRIC_READ].size_sum);
+	rsize->total_ops = cpu_to_le64(rd.total);
+	rsize->total_size = cpu_to_le64(rd.size_sum);
 	items++;
 
 	/* encode the write io size metric */
@@ -273,8 +278,8 @@ static bool ceph_mdsc_send_metrics(struct ceph_mds_client *mdsc,
 	wsize->header.ver = 1;
 	wsize->header.compat = 1;
 	wsize->header.data_len = cpu_to_le32(sizeof(*wsize) - header_len);
-	wsize->total_ops = cpu_to_le64(m->metric[METRIC_WRITE].total);
-	wsize->total_size = cpu_to_le64(m->metric[METRIC_WRITE].size_sum);
+	wsize->total_ops = cpu_to_le64(wr.total);
+	wsize->total_size = cpu_to_le64(wr.size_sum);
 	items++;
 
 	cursor = wsize + 1;
@@ -404,10 +409,17 @@ static void metric_delayed_work(struct work_struct *work)
 	metric_schedule_delayed(m);
 }
 
+static void ceph_metric_reset(struct ceph_metric *m)
+{
+	memset(m, 0, sizeof(*m));
+	spin_lock_init(&m->lock);
+	m->size_min = U64_MAX;
+	m->latency_min = KTIME_MAX;
+}
+
 int ceph_metric_init(struct ceph_client_metric *m)
 {
-	struct ceph_metric *metric;
-	int ret, i;
+	int ret, cpu, i;
 
 	if (!m)
 		return -EINVAL;
@@ -436,18 +448,14 @@ int ceph_metric_init(struct ceph_client_metric *m)
 	if (ret)
 		goto err_i_caps_mis;
 
-	for (i = 0; i < METRIC_MAX; i++) {
-		metric = &m->metric[i];
-		spin_lock_init(&metric->lock);
-		metric->size_sum = 0;
-		metric->size_min = U64_MAX;
-		metric->size_max = 0;
-		metric->total = 0;
-		metric->latency_sum = 0;
-		metric->latency_avg = 0;
-		metric->latency_sq_sum = 0;
-		metric->latency_min = KTIME_MAX;
-		metric->latency_max = 0;
+	m->io = alloc_percpu(struct ceph_metric_pcpu);
+	if (!m->io) {
+		ret = -ENOMEM;
+		goto err_io;
+	}
+	for_each_possible_cpu(cpu) {
+		for (i = 0; i < METRIC_MAX; i++)
+			ceph_metric_reset(&per_cpu_ptr(m->io, cpu)->metric[i]);
 	}
 
 	ret = percpu_counter_init(&m->opened_files, 0, GFP_KERNEL);
@@ -470,6 +478,8 @@ int ceph_metric_init(struct ceph_client_metric *m)
 err_opened_inodes:
 	percpu_counter_destroy(&m->opened_files);
 err_opened_files:
+	free_percpu(m->io);
+err_io:
 	percpu_counter_destroy(&m->i_caps_mis);
 err_i_caps_mis:
 	percpu_counter_destroy(&m->i_caps_hit);
@@ -495,6 +505,7 @@ void ceph_metric_destroy(struct ceph_client_metric *m)
 	percpu_counter_destroy(&m->total_inodes);
 	percpu_counter_destroy(&m->opened_inodes);
 	percpu_counter_destroy(&m->opened_files);
+	free_percpu(m->io);
 	percpu_counter_destroy(&m->i_caps_mis);
 	percpu_counter_destroy(&m->i_caps_hit);
 	percpu_counter_destroy(&m->total_caps);
@@ -528,16 +539,19 @@ static inline void __update_mean_and_stdev(ktime_t total, ktime_t *lavg,
 	}
 }
 
-void ceph_update_metrics(struct ceph_metric *m,
+void ceph_update_metrics(struct ceph_client_metric *cm, int type,
 			 ktime_t r_start, ktime_t r_end,
 			 unsigned int size, int rc)
 {
 	ktime_t lat = ktime_sub(r_end, r_start);
+	struct ceph_metric *m;
 	ktime_t total;
 
 	if (unlikely(rc < 0 && rc != -ENOENT && rc != -ETIMEDOUT))
 		return;
 
+	/* the lock covers a task that migrates, and ceph_metric_sum() */
+	m = &raw_cpu_ptr(cm->io)->metric[type];
 	spin_lock(&m->lock);
 	total = ++m->total;
 	m->size_sum += size;
@@ -548,3 +562,57 @@ void ceph_update_metrics(struct ceph_metric *m,
 				lat);
 	spin_unlock(&m->lock);
 }
+
+/*
+ * Add up what all CPUs have counted for one type of I/O.
+ *
+ * With n1, n2 samples of mean avg1, avg2, the sum of the squared
+ * differences from the common mean is
+ *
+ *	sq1 + sq2 + (avg1 - avg2)^2 * n1 * n2 / (n1 + n2)
+ */
+void ceph_metric_sum(struct ceph_client_metric *cm, int type,
+		     struct ceph_metric *sum)
+{
+	int cpu;
+
+	ceph_metric_reset(sum);
+
+	for_each_possible_cpu(cpu) {
+		struct ceph_metric *m = &per_cpu_ptr(cm->io, cpu)->metric[type];
+		u64 sq, n, q, r;
+		s64 delta;
+
+		spin_lock(&m->lock);
+		if (!m->total) {
+			spin_unlock(&m->lock);
+			continue;
+		}
+		if (sum->total) {
+			delta = m->latency_avg - sum->latency_avg;
+			sq = delta * delta;
+			n = sum->total + m->total;
+			/*
+			 * Few samples: do not lose the fraction.  Many: sq
+			 * times the product may not fit into 64 bits.
+			 */
+			q = mul_u64_u64_div_u64(sum->total, m->total, n);
+			r = sum->total * m->total - q * n;
+			sum->latency_sq_sum += sq * q +
+				mul_u64_u64_div_u64(sq, r, n);
+		}
+		sum->latency_sq_sum += m->latency_sq_sum;
+		sum->total += m->total;
+		sum->size_sum += m->size_sum;
+		sum->latency_sum += m->latency_sum;
+		METRIC_UPDATE_MIN_MAX(sum->size_min, sum->size_max, m->size_min);
+		METRIC_UPDATE_MIN_MAX(sum->size_min, sum->size_max, m->size_max);
+		METRIC_UPDATE_MIN_MAX(sum->latency_min, sum->latency_max,
+				      m->latency_min);
+		METRIC_UPDATE_MIN_MAX(sum->latency_min, sum->latency_max,
+				      m->latency_max);
+		spin_unlock(&m->lock);
+
+		sum->latency_avg = div64_s64(sum->latency_sum, sum->total);
+	}
+}
diff --git a/fs/ceph/metric.h b/fs/ceph/metric.h
index 1c58ab0eb005..70bc0f43f06a 100644
--- a/fs/ceph/metric.h
+++ b/fs/ceph/metric.h
@@ -201,6 +201,11 @@ struct ceph_metric {
 	ktime_t latency_max;
 };
 
+/* One CPU's share of the I/O metrics, see ceph_metric_sum() */
+struct ceph_metric_pcpu {
+	struct ceph_metric metric[METRIC_MAX];
+} ____cacheline_aligned_in_smp;
+
 /* This is the global metrics */
 struct ceph_client_metric {
 	struct percpu_counter total_dentries;
@@ -211,7 +216,7 @@ struct ceph_client_metric {
 	struct percpu_counter i_caps_hit;
 	struct percpu_counter i_caps_mis;
 
-	struct ceph_metric metric[METRIC_MAX];
+	struct ceph_metric_pcpu __percpu *io;
 
 	/* The total number of directories and files that are opened */
 	struct percpu_counter opened_files;
@@ -246,7 +251,10 @@ static inline void ceph_update_cap_mis(struct ceph_client_metric *m)
 	percpu_counter_inc(&m->i_caps_mis);
 }
 
-extern void ceph_update_metrics(struct ceph_metric *m,
+extern void ceph_metric_sum(struct ceph_client_metric *m, int type,
+			    struct ceph_metric *sum);
+
+extern void ceph_update_metrics(struct ceph_client_metric *m, int type,
 				ktime_t r_start, ktime_t r_end,
 				unsigned int size, int rc);
 
@@ -254,28 +262,28 @@ static inline void ceph_update_read_metrics(struct ceph_client_metric *m,
 					    ktime_t r_start, ktime_t r_end,
 					    unsigned int size, int rc)
 {
-	ceph_update_metrics(&m->metric[METRIC_READ],
+	ceph_update_metrics(m, METRIC_READ,
 			    r_start, r_end, size, rc);
 }
 static inline void ceph_update_write_metrics(struct ceph_client_metric *m,
 					     ktime_t r_start, ktime_t r_end,
 					     unsigned int size, int rc)
 {
-	ceph_update_metrics(&m->metric[METRIC_WRITE],
+	ceph_update_metrics(m, METRIC_WRITE,
 			    r_start, r_end, size, rc);
 }
 static inline void ceph_update_metadata_metrics(struct ceph_client_metric *m,
 						ktime_t r_start, ktime_t r_end,
 						int rc)
 {
-	ceph_update_metrics(&m->metric[METRIC_METADATA],
+	ceph_update_metrics(m, METRIC_METADATA,
 			    r_start, r_end, 0, rc);
 }
 static inline void ceph_update_copyfrom_metrics(struct ceph_client_metric *m,
 						ktime_t r_start, ktime_t r_end,
 						unsigned int size, int rc)
 {
-	ceph_update_metrics(&m->metric[METRIC_COPYFROM],
+	ceph_update_metrics(m, METRIC_COPYFROM,
 			    r_start, r_end, size, rc);
 }
 #endif /* _FS_CEPH_MDS_METRIC_H */

-- 
2.53.0

