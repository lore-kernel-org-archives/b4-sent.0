From: Xiubo Li <xiubo.li@clyso.com>
Date: Thu, 31 Dec 2026 09:20:37 +0100
Subject: [PATCH 08/11] ceph: check the lease of a dentry without d_lock
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-ceph-scalability-v1-8-75fc86bb7c08@clyso.com>
References: <20261231-ceph-scalability-v1-0-75fc86bb7c08@clyso.com>
In-Reply-To: <20261231-ceph-scalability-v1-0-75fc86bb7c08@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798705239; l=12964;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=lJGAwJHaMzeZDI+91fxO+y/fHopmi6l8f1hC5sxMqm4=;
 b=Puy8m1W4ZphLvIzfsAIFXLpt7nmQ65Q+eIfbhEqjzBcWDlHnamEQbL7LSwK0cKUkMFg/QzDuM
 xR34RoeOsVTDKpfT2WP6Q997XPps4XsSP1vv647BfN664e8dfOTPWJF
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

For each component of a path ceph_d_revalidate() takes the d_lock of the
dentry to look for a lease of its own, then i_ceph_lock of the parent to
check FILE_SHARED, and d_lock again to compare lease_shared_gen.  Threads
that work below one directory all take the locks of that directory's
dentry.

Look for the directory-wide lease first, and without a lock:

- ceph_caps_issued_mask_fast() tells if FILE_SHARED is issued;

- d_seq tells if the dentry has been moved while we compared its
  lease_shared_gen with i_shared_gen of the parent;

- __ceph_dentry_dir_lease_touch() has nothing to do if the dentry is on
  the list of the directory-wide leases and marked as referenced.  The
  mark is cleared by __dentry_leases_walk(), and the next lookup goes
  the old way then and sets it again.

Then look for a lease of the dentry itself without a lock.  That is what
we get if other clients change the parent.  Its session, generation and
end change together in __update_dentry_lease() only, and get a seqcount
for that.  Everybody else ends the lease with a single store.

In any other case, also if a lease of the dentry has to be renewed, do
what we did before.  Free ceph_dentry_info after a grace period for that.
It grows from 104 to 128 bytes.

28 threads, latency in us, median of 5 runs, release kernel, cluster of
three OSDs and one MDS in the same VM; "before" has the patches up to the
previous one:

                    kops/s    p50   p90   p95   p99 p99.9 p99.99    max
stat         before   1224   25.9  31.5  32.8  35.8  38.9   78.8    299
             after   10758   2.43  3.33  3.65  4.48  8.58   10.2    467
stat, deep   before   1128   25.6  33.8  36.9  44.0  54.3   77.8   1018
             after    5247   5.18  7.04  7.68  9.34  12.4   14.8    449
open, own    before    531   52.7  69.6  73.7  77.8  84.0    166    674
             after     891   31.2  44.0  46.6  52.2  64.5   94.2    506
open, shared before    551   49.7  67.6  72.7  77.8  84.0    126    368
             after     888   31.2  44.0  46.6  52.2  64.0   87.0    365

"stat" and "own" are of one file per thread, each in its own directory
below a common one, "deep" of files in one directory five levels down,
"shared" of files in one directory.

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/dir.c        | 120 +++++++++++++++++++++++++++++++++++++++++++++------
 fs/ceph/file.c       |   2 +-
 fs/ceph/inode.c      |  17 +++++---
 fs/ceph/mds_client.c |   8 ++--
 fs/ceph/super.h      |   3 ++
 5 files changed, 126 insertions(+), 24 deletions(-)

diff --git a/fs/ceph/dir.c b/fs/ceph/dir.c
index 7d4e7794e18d..90b0f56d7425 100644
--- a/fs/ceph/dir.c
+++ b/fs/ceph/dir.c
@@ -48,8 +48,9 @@ static int ceph_d_init(struct dentry *dentry)
 	di->dentry = dentry;
 	di->lease_session = NULL;
 	di->time = jiffies;
-	dentry->d_fsdata = di;
 	INIT_LIST_HEAD(&di->lease_list);
+	seqcount_spinlock_init(&di->lease_seqcount, &dentry->d_lock);
+	dentry->d_fsdata = di;
 
 	percpu_counter_inc(&mdsc->metric.total_dentries);
 
@@ -862,7 +863,8 @@ static struct dentry *ceph_lookup(struct inode *dir, struct dentry *dentry,
 			      ceph_vinop(dir));
 			if (d_unhashed(dentry))
 				d_add(dentry, NULL);
-			di->lease_shared_gen = atomic_read(&ci->i_shared_gen);
+			WRITE_ONCE(di->lease_shared_gen,
+				   atomic_read(&ci->i_shared_gen));
 			return NULL;
 		}
 		spin_unlock(&ci->i_ceph_lock);
@@ -1599,8 +1601,8 @@ static void __dentry_dir_lease_touch(struct ceph_mds_client* mdsc,
 				     struct ceph_dentry_info *di)
 {
 	di->flags &= ~(CEPH_DENTRY_LEASE_LIST | CEPH_DENTRY_REFERENCED);
-	di->lease_gen = 0;
-	di->time = jiffies;
+	WRITE_ONCE(di->lease_gen, 0);
+	WRITE_ONCE(di->time, jiffies);
 	list_move_tail(&di->lease_list, &mdsc->dentry_dir_leases);
 }
 
@@ -1801,7 +1803,7 @@ static enum lease_check_result __dir_lease_check(const struct dentry *dentry,
 		    (di->flags & CEPH_DENTRY_REFERENCED))
 			return TOUCH;
 		/* invalidate dir lease */
-		di->lease_shared_gen = 0;
+		WRITE_ONCE(di->lease_shared_gen, 0);
 	}
 	return DELETE;
 }
@@ -1850,8 +1852,8 @@ void ceph_invalidate_dentry_lease(struct dentry *dentry)
 {
 	struct ceph_dentry_info *di = ceph_dentry(dentry);
 	spin_lock(&dentry->d_lock);
-	di->time = jiffies;
-	di->lease_shared_gen = 0;
+	WRITE_ONCE(di->time, jiffies);
+	WRITE_ONCE(di->lease_shared_gen, 0);
 	di->flags &= ~CEPH_DENTRY_PRIMARY_LINK;
 	__dentry_lease_unlist(di);
 	spin_unlock(&dentry->d_lock);
@@ -1881,10 +1883,46 @@ static bool __dentry_lease_is_valid(struct ceph_dentry_info *di)
 		    time_before(jiffies, di->time))
 			return true;
 	}
-	di->lease_gen = 0;
+	WRITE_ONCE(di->lease_gen, 0);
 	return false;
 }
 
+/*
+ * Check without d_lock if the lease of a dentry is valid.
+ *
+ * False means nothing: the caller has to look with d_lock held.  That is so
+ * as well if the lease has to be renewed.
+ */
+static bool dentry_lease_is_valid_fast(struct dentry *dentry)
+{
+	struct ceph_mds_session *session;
+	struct ceph_dentry_info *di;
+	unsigned long renew_after;
+	unsigned int seq;
+	bool valid = false;
+
+	/* di and the session are not freed before rcu_read_unlock() */
+	rcu_read_lock();
+	di = READ_ONCE(dentry->d_fsdata);
+	if (!di)
+		goto out;
+
+	seq = raw_seqcount_begin(&di->lease_seqcount);
+	session = READ_ONCE(di->lease_session);
+	if (!session)
+		goto out;
+
+	renew_after = READ_ONCE(di->lease_renew_after);
+	valid = READ_ONCE(di->lease_gen) == atomic_read(&session->s_cap_gen) &&
+		time_before(jiffies, READ_ONCE(session->s_cap_ttl)) &&
+		time_before(jiffies, READ_ONCE(di->time)) &&
+		!(renew_after && time_after(jiffies, renew_after)) &&
+		!read_seqcount_retry(&di->lease_seqcount, seq);
+out:
+	rcu_read_unlock();
+	return valid;
+}
+
 static int dentry_lease_is_valid(struct dentry *dentry, unsigned int flags)
 {
 	struct ceph_dentry_info *di;
@@ -1911,7 +1949,7 @@ static int dentry_lease_is_valid(struct dentry *dentry, unsigned int flags)
 			} else {
 				session = ceph_get_mds_session(di->lease_session);
 				seq = di->lease_seq;
-				di->lease_renew_after = 0;
+				WRITE_ONCE(di->lease_renew_after, 0);
 				di->lease_renew_from = jiffies;
 			}
 		}
@@ -1955,7 +1993,62 @@ static int __dir_lease_try_check(const struct dentry *dentry)
 	}
 
 	if (!valid)
-		di->lease_shared_gen = 0;
+		WRITE_ONCE(di->lease_shared_gen, 0);
+	return valid;
+}
+
+/*
+ * Check without any lock if the directory-wide lease of a dentry is valid.
+ *
+ * False means nothing: the caller has to look with the locks held.  That is
+ * so as well if __ceph_dentry_dir_lease_touch() had something to do.
+ */
+static bool dir_lease_is_valid_fast(struct inode *dir, struct dentry *dentry)
+{
+	struct ceph_inode_info *ci = ceph_inode(dir);
+	const unsigned long mask = CEPH_DENTRY_REFERENCED |
+		CEPH_DENTRY_LEASE_LIST | CEPH_DENTRY_SHRINK_LIST;
+	struct ceph_dentry_info *di;
+	unsigned long renew_after;
+	unsigned int seq;
+	int shared_gen;
+	bool valid = false;
+
+	/* __ceph_touch_fmode() has to put the inode on a delay list */
+	if (list_empty_careful(&ci->i_cap_delay_list))
+		return false;
+
+	rcu_read_lock();
+	seq = raw_seqcount_begin(&dentry->d_seq);
+	di = READ_ONCE(dentry->d_fsdata);
+	if (!di || (READ_ONCE(di->flags) & mask) != CEPH_DENTRY_REFERENCED ||
+	    list_empty(&di->lease_list))
+		goto out;
+
+	/* dentry_lease_is_valid() has to renew the lease of the dentry */
+	renew_after = READ_ONCE(di->lease_renew_after);
+	if (renew_after && time_after(jiffies, renew_after) &&
+	    time_before(jiffies, READ_ONCE(di->time)))
+		goto out;
+
+	/*
+	 * i_shared_gen goes up before FILE_SHARED is published again, so
+	 * if it was lost and is back we see the new value.
+	 */
+	if (!ceph_caps_issued_mask_fast(ci, CEPH_CAP_FILE_SHARED))
+		goto out;
+	smp_rmb();	/* pairs with __ceph_publish_auth_cap() */
+	shared_gen = atomic_read(&ci->i_shared_gen);
+
+	/* a dentry that moves gets the i_shared_gen of its new parent */
+	valid = READ_ONCE(di->lease_shared_gen) == shared_gen &&
+		d_inode_rcu(READ_ONCE(dentry->d_parent)) == dir &&
+		!read_seqcount_retry(&dentry->d_seq, seq);
+out:
+	rcu_read_unlock();
+
+	if (valid && READ_ONCE(ci->i_last_rd) != jiffies)
+		WRITE_ONCE(ci->i_last_rd, jiffies);
 	return valid;
 }
 
@@ -2084,7 +2177,10 @@ static int ceph_d_revalidate(struct inode *dir, const struct qstr *name,
 		/* the .snap dentry itself */
 		valid = 1;
 	} else {
-		valid = dentry_lease_is_valid(dentry, flags);
+		valid = dir_lease_is_valid_fast(dir, dentry) ||
+			dentry_lease_is_valid_fast(dentry);
+		if (!valid)
+			valid = dentry_lease_is_valid(dentry, flags);
 		if (valid == -ECHILD)
 			return valid;
 		if (valid || dir_lease_is_valid(dir, dentry, mdsc)) {
@@ -2192,7 +2288,7 @@ static void ceph_d_release(struct dentry *dentry)
 	spin_unlock(&dentry->d_lock);
 
 	ceph_put_mds_session(di->lease_session);
-	kmem_cache_free(ceph_dentry_cachep, di);
+	kfree_rcu(di, rcu);	/* dir_lease_is_valid_fast() */
 }
 
 /*
diff --git a/fs/ceph/file.c b/fs/ceph/file.c
index 98ccdf02e176..bc3f6654ffca 100644
--- a/fs/ceph/file.c
+++ b/fs/ceph/file.c
@@ -551,7 +551,7 @@ static int try_prep_async_create(struct inode *dir, struct dentry *dentry,
 		if (!__ceph_dir_is_complete(ci))
 			goto no_async;
 		spin_lock(&dentry->d_lock);
-		di->lease_shared_gen = atomic_read(&ci->i_shared_gen);
+		WRITE_ONCE(di->lease_shared_gen, atomic_read(&ci->i_shared_gen));
 		spin_unlock(&dentry->d_lock);
 	} else if (atomic_read(&ci->i_shared_gen) !=
 		   READ_ONCE(di->lease_shared_gen)) {
diff --git a/fs/ceph/inode.c b/fs/ceph/inode.c
index c15612eef2c4..7d2d2590408b 100644
--- a/fs/ceph/inode.c
+++ b/fs/ceph/inode.c
@@ -1522,7 +1522,8 @@ static void __update_dentry_lease(struct inode *dir, struct dentry *dentry,
 	else
 		di->flags &= ~CEPH_DENTRY_PRIMARY_LINK;
 
-	di->lease_shared_gen = atomic_read(&ceph_inode(dir)->i_shared_gen);
+	WRITE_ONCE(di->lease_shared_gen,
+		   atomic_read(&ceph_inode(dir)->i_shared_gen));
 	if (!(mask & CEPH_LEASE_VALID)) {
 		__ceph_dentry_dir_lease_touch(di);
 		return;
@@ -1532,18 +1533,20 @@ static void __update_dentry_lease(struct inode *dir, struct dentry *dentry,
 	    time_before(ttl, di->time))
 		return;  /* we already have a newer lease. */
 
+	write_seqcount_begin(&di->lease_seqcount);
 	if (di->lease_session && di->lease_session != session) {
 		*old_lease_session = di->lease_session;
 		di->lease_session = NULL;
 	}
 
 	if (!di->lease_session)
-		di->lease_session = ceph_get_mds_session(session);
-	di->lease_gen = atomic_read(&session->s_cap_gen);
+		WRITE_ONCE(di->lease_session, ceph_get_mds_session(session));
+	WRITE_ONCE(di->lease_gen, atomic_read(&session->s_cap_gen));
 	di->lease_seq = le32_to_cpu(lease->seq);
-	di->lease_renew_after = half_ttl;
+	WRITE_ONCE(di->lease_renew_after, half_ttl);
 	di->lease_renew_from = 0;
-	di->time = ttl;
+	WRITE_ONCE(di->time, ttl);
+	write_seqcount_end(&di->lease_seqcount);
 
 	__ceph_dentry_lease_touch(di);
 }
@@ -1630,8 +1633,8 @@ static int splice_dentry(struct dentry **pdn, struct inode *in)
 
 			realdn->d_op->d_prune(realdn);
 
-			di->time = jiffies;
-			di->lease_shared_gen = 0;
+			WRITE_ONCE(di->time, jiffies);
+			WRITE_ONCE(di->lease_shared_gen, 0);
 			di->offset = 0;
 
 			spin_unlock(&realdn->d_lock);
diff --git a/fs/ceph/mds_client.c b/fs/ceph/mds_client.c
index 6b9af9f29e7a..64f1ebffe30c 100644
--- a/fs/ceph/mds_client.c
+++ b/fs/ceph/mds_client.c
@@ -6286,7 +6286,7 @@ void __ceph_mdsc_drop_dentry_lease(struct dentry *dentry)
 	struct ceph_dentry_info *di = ceph_dentry(dentry);
 
 	ceph_put_mds_session(di->lease_session);
-	di->lease_session = NULL;
+	WRITE_ONCE(di->lease_session, NULL);
 }
 
 static void handle_lease(struct ceph_mds_client *mdsc,
@@ -6366,9 +6366,9 @@ static void handle_lease(struct ceph_mds_client *mdsc,
 				msecs_to_jiffies(le32_to_cpu(h->duration_ms));
 
 			di->lease_seq = seq;
-			di->time = di->lease_renew_from + duration;
-			di->lease_renew_after = di->lease_renew_from +
-				(duration >> 1);
+			WRITE_ONCE(di->time, di->lease_renew_from + duration);
+			WRITE_ONCE(di->lease_renew_after,
+				   di->lease_renew_from + (duration >> 1));
 			di->lease_renew_from = 0;
 		}
 		break;
diff --git a/fs/ceph/super.h b/fs/ceph/super.h
index abffa1caf799..13fa86d17605 100644
--- a/fs/ceph/super.h
+++ b/fs/ceph/super.h
@@ -364,6 +364,9 @@ struct ceph_dentry_info {
 	unsigned long lease_renew_after, lease_renew_from;
 	unsigned long time;
 	u64 offset;
+	/* for a change of lease_session, lease_gen and time together */
+	seqcount_spinlock_t lease_seqcount;
+	struct rcu_head rcu;
 };
 
 #define CEPH_DENTRY_REFERENCED		(1 << 0)

-- 
2.53.0

