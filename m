From: Xiubo Li <xiubo.li@clyso.com>
Date: Thu, 31 Dec 2026 09:20:32 +0100
Subject: [PATCH 03/11] ceph: count the open files, caps and dentries per
 CPU
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-ceph-scalability-v1-3-75fc86bb7c08@clyso.com>
References: <20261231-ceph-scalability-v1-0-75fc86bb7c08@clyso.com>
In-Reply-To: <20261231-ceph-scalability-v1-0-75fc86bb7c08@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798705239; l=9587;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=ZXr4lIWa8W169rzUy/VufcUpsTAa9eTT3AD/fOInwVU=;
 b=hvi5ClTjp7Lc6xx9a2drZczf+qJ2bKbD805gM0hOZRCpcUK7cV6W6ETHSzWyF9z7H5UZuUshB
 JRTUPj5UQ6DAUoVw2YrUV4hTVNXD6TOJlFpLMfHu3QepCroMfNqFq6w
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

opened_files, total_caps and total_dentries are atomics that every open
and close, every cap added or removed and every dentry allocated or
freed changes, for the whole mount.  They also share cache lines with
the percpu_counters around them, whose per-CPU pointer every lookup and
every cap check reads.

Only the metrics sender, once per second, and debugfs read them.  Make
them percpu_counters like total_inodes and opened_inodes next to them.

None of the loads that were measured (stat, fstat, open, cached and
direct 4 KiB I/O with 28 threads) shows a difference with this patch alone.

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/caps.c       |  8 ++++----
 fs/ceph/debugfs.c    |  8 ++++----
 fs/ceph/dir.c        |  4 ++--
 fs/ceph/mds_client.c |  2 +-
 fs/ceph/metric.c     | 31 ++++++++++++++++++++++++-------
 fs/ceph/metric.h     |  6 +++---
 6 files changed, 38 insertions(+), 21 deletions(-)

diff --git a/fs/ceph/caps.c b/fs/ceph/caps.c
index 617047ad2aa9..60c6dacde55d 100644
--- a/fs/ceph/caps.c
+++ b/fs/ceph/caps.c
@@ -785,7 +785,7 @@ void ceph_add_cap(struct inode *inode,
 		spin_lock(&session->s_cap_lock);
 		list_add_tail(&cap->session_caps, &session->s_caps);
 		session->s_nr_caps++;
-		atomic64_inc(&mdsc->metric.total_caps);
+		percpu_counter_inc(&mdsc->metric.total_caps);
 		spin_unlock(&session->s_cap_lock);
 	} else {
 		spin_lock(&session->s_cap_lock);
@@ -1364,7 +1364,7 @@ static void __ceph_remove_cap(struct ceph_inode_info *ci, struct ceph_cap *cap,
 	} else {
 		list_del_init(&cap->session_caps);
 		session->s_nr_caps--;
-		atomic64_dec(&mdsc->metric.total_caps);
+		percpu_counter_dec(&mdsc->metric.total_caps);
 		cap->session = NULL;
 		removed = 1;
 	}
@@ -5369,7 +5369,7 @@ void ceph_get_fmode(struct ceph_inode_info *ci, int fmode, int count)
 	int i;
 
 	if (count == 1)
-		atomic64_inc(&mdsc->metric.opened_files);
+		percpu_counter_inc(&mdsc->metric.opened_files);
 
 	spin_lock(&ci->i_ceph_lock);
 	for (i = 0; i < CEPH_FILE_MODE_BITS; i++) {
@@ -5403,7 +5403,7 @@ void ceph_put_fmode(struct ceph_inode_info *ci, int fmode, int count)
 	int i;
 
 	if (count == 1)
-		atomic64_dec(&mdsc->metric.opened_files);
+		percpu_counter_dec(&mdsc->metric.opened_files);
 
 	spin_lock(&ci->i_ceph_lock);
 	for (i = 0; i < CEPH_FILE_MODE_BITS; i++) {
diff --git a/fs/ceph/debugfs.c b/fs/ceph/debugfs.c
index 7851cfe51d06..23a5e9078bd9 100644
--- a/fs/ceph/debugfs.c
+++ b/fs/ceph/debugfs.c
@@ -197,9 +197,9 @@ static int metrics_file_show(struct seq_file *s, void *p)
 	seq_printf(s, "%-35s%lld\n", "total inodes",
 		   percpu_counter_sum(&m->total_inodes));
 	seq_printf(s, "%-35s%lld\n", "opened files",
-		   atomic64_read(&m->opened_files));
+		   percpu_counter_sum_positive(&m->opened_files));
 	seq_printf(s, "%-35s%lld\n", "pinned i_caps",
-		   atomic64_read(&m->total_caps));
+		   percpu_counter_sum_positive(&m->total_caps));
 	seq_printf(s, "%-35s%lld\n", "opened inodes",
 		   percpu_counter_sum(&m->opened_inodes));
 	return 0;
@@ -277,11 +277,11 @@ static int metrics_caps_show(struct seq_file *s, void *p)
 	seq_printf(s, "-------------------------------------------------\n");
 
 	seq_printf(s, "%-14s%-16lld%-16lld%lld\n", "d_lease",
-		   atomic64_read(&m->total_dentries),
+		   percpu_counter_sum_positive(&m->total_dentries),
 		   percpu_counter_sum(&m->d_lease_mis),
 		   percpu_counter_sum(&m->d_lease_hit));
 
-	nr_caps = atomic64_read(&m->total_caps);
+	nr_caps = percpu_counter_sum_positive(&m->total_caps);
 	seq_printf(s, "%-14s%-16d%-16lld%lld\n", "caps", nr_caps,
 		   percpu_counter_sum(&m->i_caps_mis),
 		   percpu_counter_sum(&m->i_caps_hit));
diff --git a/fs/ceph/dir.c b/fs/ceph/dir.c
index 08030007c26b..4a6eed65a8e3 100644
--- a/fs/ceph/dir.c
+++ b/fs/ceph/dir.c
@@ -51,7 +51,7 @@ static int ceph_d_init(struct dentry *dentry)
 	dentry->d_fsdata = di;
 	INIT_LIST_HEAD(&di->lease_list);
 
-	atomic64_inc(&mdsc->metric.total_dentries);
+	percpu_counter_inc(&mdsc->metric.total_dentries);
 
 	return 0;
 }
@@ -2185,7 +2185,7 @@ static void ceph_d_release(struct dentry *dentry)
 
 	doutc(fsc->client, "dentry %p '%pd'\n", dentry, dentry);
 
-	atomic64_dec(&fsc->mdsc->metric.total_dentries);
+	percpu_counter_dec(&fsc->mdsc->metric.total_dentries);
 
 	spin_lock(&dentry->d_lock);
 	__dentry_lease_unlist(di);
diff --git a/fs/ceph/mds_client.c b/fs/ceph/mds_client.c
index 5931d6d819dc..48a73ec97446 100644
--- a/fs/ceph/mds_client.c
+++ b/fs/ceph/mds_client.c
@@ -2010,7 +2010,7 @@ int ceph_iterate_session_caps(struct ceph_mds_session *session,
 			cap->session = NULL;
 			list_del_init(&cap->session_caps);
 			session->s_nr_caps--;
-			atomic64_dec(&session->s_mdsc->metric.total_caps);
+			percpu_counter_dec(&session->s_mdsc->metric.total_caps);
 			if (cap->queue_release)
 				__ceph_queue_cap_release(session, cap);
 			else
diff --git a/fs/ceph/metric.c b/fs/ceph/metric.c
index b6450fdace94..5eb83a9b079a 100644
--- a/fs/ceph/metric.c
+++ b/fs/ceph/metric.c
@@ -104,7 +104,7 @@ static bool ceph_mdsc_send_metrics(struct ceph_mds_client *mdsc,
 	struct ceph_write_io_size *wsize;
 	struct ceph_client_metric *m = &mdsc->metric;
 	struct ceph_subvol_metric_snapshot *subvols = NULL;
-	u64 nr_caps = atomic64_read(&m->total_caps);
+	u64 nr_caps = percpu_counter_sum_positive(&m->total_caps);
 	u32 header_len = sizeof(struct ceph_metric_header);
 	struct ceph_client *cl = mdsc->fsc->client;
 	struct ceph_msg *msg;
@@ -222,7 +222,7 @@ static bool ceph_mdsc_send_metrics(struct ceph_mds_client *mdsc,
 	dlease->header.data_len = cpu_to_le32(sizeof(*dlease) - header_len);
 	dlease->hit = cpu_to_le64(percpu_counter_sum(&m->d_lease_hit));
 	dlease->mis = cpu_to_le64(percpu_counter_sum(&m->d_lease_mis));
-	dlease->total = cpu_to_le64(atomic64_read(&m->total_dentries));
+	dlease->total = cpu_to_le64(percpu_counter_sum_positive(&m->total_dentries));
 	items++;
 
 	sum = percpu_counter_sum(&m->total_inodes);
@@ -233,7 +233,7 @@ static bool ceph_mdsc_send_metrics(struct ceph_mds_client *mdsc,
 	files->header.ver = 1;
 	files->header.compat = 1;
 	files->header.data_len = cpu_to_le32(sizeof(*files) - header_len);
-	files->opened_files = cpu_to_le64(atomic64_read(&m->opened_files));
+	files->opened_files = cpu_to_le64(percpu_counter_sum_positive(&m->opened_files));
 	files->total = cpu_to_le64(sum);
 	items++;
 
@@ -412,16 +412,22 @@ int ceph_metric_init(struct ceph_client_metric *m)
 	if (!m)
 		return -EINVAL;
 
-	atomic64_set(&m->total_dentries, 0);
-	ret = percpu_counter_init(&m->d_lease_hit, 0, GFP_KERNEL);
+	ret = percpu_counter_init(&m->total_dentries, 0, GFP_KERNEL);
 	if (ret)
 		return ret;
 
+	ret = percpu_counter_init(&m->d_lease_hit, 0, GFP_KERNEL);
+	if (ret)
+		goto err_d_lease_hit;
+
 	ret = percpu_counter_init(&m->d_lease_mis, 0, GFP_KERNEL);
 	if (ret)
 		goto err_d_lease_mis;
 
-	atomic64_set(&m->total_caps, 0);
+	ret = percpu_counter_init(&m->total_caps, 0, GFP_KERNEL);
+	if (ret)
+		goto err_total_caps;
+
 	ret = percpu_counter_init(&m->i_caps_hit, 0, GFP_KERNEL);
 	if (ret)
 		goto err_i_caps_hit;
@@ -444,7 +450,9 @@ int ceph_metric_init(struct ceph_client_metric *m)
 		metric->latency_max = 0;
 	}
 
-	atomic64_set(&m->opened_files, 0);
+	ret = percpu_counter_init(&m->opened_files, 0, GFP_KERNEL);
+	if (ret)
+		goto err_opened_files;
 	ret = percpu_counter_init(&m->opened_inodes, 0, GFP_KERNEL);
 	if (ret)
 		goto err_opened_inodes;
@@ -460,13 +468,19 @@ int ceph_metric_init(struct ceph_client_metric *m)
 err_total_inodes:
 	percpu_counter_destroy(&m->opened_inodes);
 err_opened_inodes:
+	percpu_counter_destroy(&m->opened_files);
+err_opened_files:
 	percpu_counter_destroy(&m->i_caps_mis);
 err_i_caps_mis:
 	percpu_counter_destroy(&m->i_caps_hit);
 err_i_caps_hit:
+	percpu_counter_destroy(&m->total_caps);
+err_total_caps:
 	percpu_counter_destroy(&m->d_lease_mis);
 err_d_lease_mis:
 	percpu_counter_destroy(&m->d_lease_hit);
+err_d_lease_hit:
+	percpu_counter_destroy(&m->total_dentries);
 
 	return ret;
 }
@@ -480,10 +494,13 @@ void ceph_metric_destroy(struct ceph_client_metric *m)
 
 	percpu_counter_destroy(&m->total_inodes);
 	percpu_counter_destroy(&m->opened_inodes);
+	percpu_counter_destroy(&m->opened_files);
 	percpu_counter_destroy(&m->i_caps_mis);
 	percpu_counter_destroy(&m->i_caps_hit);
+	percpu_counter_destroy(&m->total_caps);
 	percpu_counter_destroy(&m->d_lease_mis);
 	percpu_counter_destroy(&m->d_lease_hit);
+	percpu_counter_destroy(&m->total_dentries);
 
 	ceph_put_mds_session(m->session);
 }
diff --git a/fs/ceph/metric.h b/fs/ceph/metric.h
index 519cd4d47aaa..1c58ab0eb005 100644
--- a/fs/ceph/metric.h
+++ b/fs/ceph/metric.h
@@ -203,18 +203,18 @@ struct ceph_metric {
 
 /* This is the global metrics */
 struct ceph_client_metric {
-	atomic64_t            total_dentries;
+	struct percpu_counter total_dentries;
 	struct percpu_counter d_lease_hit;
 	struct percpu_counter d_lease_mis;
 
-	atomic64_t            total_caps;
+	struct percpu_counter total_caps;
 	struct percpu_counter i_caps_hit;
 	struct percpu_counter i_caps_mis;
 
 	struct ceph_metric metric[METRIC_MAX];
 
 	/* The total number of directories and files that are opened */
-	atomic64_t opened_files;
+	struct percpu_counter opened_files;
 
 	/* The total number of inodes that have opened files or directories */
 	struct percpu_counter opened_inodes;

-- 
2.53.0

