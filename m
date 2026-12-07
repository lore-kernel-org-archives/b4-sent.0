From: Christoph Engelbert <me@noctarius.com>
Date: Mon, 07 Dec 2026 13:29:29 +0100
Subject: [PATCH v2 4/4] pNFS: reclaim uncommitted layout writes after a
 server restart
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-pnfs-layoutcommit-reclaim-nfs-testing-v2-4-431666b0df15@noctarius.com>
References: <20261207-pnfs-layoutcommit-reclaim-nfs-testing-v2-0-431666b0df15@noctarius.com>
In-Reply-To: <20261207-pnfs-layoutcommit-reclaim-nfs-testing-v2-0-431666b0df15@noctarius.com>
To: Trond Myklebust <trondmy@kernel.org>, Anna Schumaker <anna@kernel.org>, 
 Fred Isaman <iisaman@citi.umich.edu>, Andy Adamson <andros@netapp.com>, 
 Alexandros Batsakis <batsakis@netapp.com>, 
 Dean Hildebrand <dhildeb@us.ibm.com>
Cc: linux-nfs@vger.kernel.org, 
 Benjamin Coddington <bcodding@hammerspace.com>, 
 Christoph Hellwig <hch@lst.de>, Chuck Lever <cel@kernel.org>, 
 Christoph Engelbert <me@noctarius.com>, 
 Trond Myklebust <Trond.Myklebust@netapp.com>, 
 Benny Halevy <bhalevy@panasas.com>, Mingyang Guo <guomingyang@nrchpc.ac.cn>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=10186; i=me@noctarius.com;
 h=from:subject:message-id; bh=hy6n2GXAVM8jNQpF+B78NAjGalEsp835VZH8RYw08lk=;
 b=owEBiQJ2/ZANAwAIAVhbnBNI3YM5AcsmYgBrFqayn0JMUz3pGlND1vRt11b/dZlzr8+6f0E37
 pXgLRNHTg2JAk8EAAEIADkWIQS7rwhH2diBc7a5gYtYW5wTSN2DOQUCaxamshsUgAAAAAAEAA5t
 YW51MiwyLjUrMS4xMiwwLDMACgkQWFucE0jdgzlOHg/+MzMm43qQJCQ4RPvyVpVghXpnLvfAGtq
 t1GGpuew6a2VpSrVqGhtNwJazJs58CnP6zke/IvvGUil6A8+J4aVlDDSyNWoIrZFqZrnVYGaAU6
 8pLP2z4XyB/udEaKwCXXRLBYsWzd3G1bs8l/mCS/sHLnGV6t0cyAp2ZbcSLDA69ZEeq/iuy2FZj
 lL5bVGe4vcaK9QRg5fQPZ63WcIPuj8sh4suukrP2g2hJsJz/tz/5YVRsIrxzH9ZBQPl4vWZ/IH4
 qmrPDsAhUjT14lFmrBcMIJXy4rK0B/LCQLqQd16ZbJ3MkIoPgMbJ0CgS1SY3ZKwnP9mAQj05EW+
 XpEFfk1pb0qnCuyWYQKTJien6ABi+t/I+ly3CtruFbY7tR1wSRPQ098eu4yzUVadIzYL5N5JFlj
 wc+RSdbDD/a+pT0qm6VJbVQlOhu11OmPFVKRGft4MhjdNWiAKmTp0euwfo6Mb+B9Jxi9XwN/Bly
 XukPs/Kp8YOroiBqZw4dl1EwhUH6q0O2KzrLR6D81USlNYMFpfVwuLnI59ZgdC8aYeJ4YzvOsJB
 AKaxUoQ4/ahQX1NSCFxOAGtMYoUNPvG6Hh9duNeZgk8afG9JLnn1GqQm0aKLZOJIbTREpDHqgMp
 UrxeRUHi8Sz3kJfiXKOSz7JAlvkTfg4h/WEseY0E38I1Td31JJso=
X-Developer-Key: i=me@noctarius.com; a=openpgp;
 fpr=BBAF0847D9D88173B6B9818B585B9C1348DD8339
X-Endpoint-Received: by B4 Relay for me@noctarius.com/default with auth_id=1712
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A client that wrote to the storage devices through a layout, and had not
committed the layout when the metadata server restarted, has data on the
devices that the server does not know about. On a block or SCSI layout
it sits in blocks the server allocated as unwritten, which every other
client reads as zeros. The writer finds out only if a LAYOUTCOMMIT it
sends after the restart fails. RFC 8881, section 12.7.4 gives a
LAYOUTCOMMIT with loca_reclaim set, sent during the server's grace
period, as the only way to recover it.

The client never sends one. On a restart, pnfs_layout_handle_reboot()
returns and invalidates the layouts, and the layout driver's record of
what was written under them goes with them.

Send a reclaiming LAYOUTCOMMIT from pnfs_layout_handle_reboot(), which
runs in the state manager after the opens are reclaimed and before
RECLAIM_COMPLETE, for every layout before it is returned or invalidated.
The layout driver encodes it in prepare_layoutcommit with args->reclaim
set, which the block and SCSI layouts, the only drivers that implement
it, now honor. The reclaim does not take NFS_INO_LAYOUTCOMMITTING: a
commit sent before the restart may still hold it, waiting for the
recovery this runs in.

A reclaim refused with NFS4ERR_DELAY is sent again after a delay. An
error that leaves the server unasked keeps the layout, and the layouts
after it, for the next pass of recovery; nfs41_sequence_done() has
already scheduled the recovery of a broken session. A server that
refuses the reclaim has lost the data, which is recorded as a writeback
error on the mapping, so that the next fsync() or close() reports it
instead of returning 0.

The layouts are no longer committed with an ordinary LAYOUTCOMMIT
before they are invalidated after a restart. That commit carries the
stateid from before the restart and is sent once recovery ends; nfsd
answers it with NFS4ERR_BADLAYOUT. The reclaim has committed the writes
or recorded their loss by then.

Fixes: 863a3c6c686d ("NFSv4.1: layoutcommit")
Signed-off-by: Christoph Engelbert <me@noctarius.com>
---
 fs/nfs/nfs4proc.c |   7 ++-
 fs/nfs/pnfs.c     | 140 ++++++++++++++++++++++++++++++++++++++++++++++++++++--
 fs/nfs/pnfs.h     |   7 +++
 3 files changed, 148 insertions(+), 6 deletions(-)

diff --git a/fs/nfs/nfs4proc.c b/fs/nfs/nfs4proc.c
index ea7bf329771e..f70a0ab5a9dc 100644
--- a/fs/nfs/nfs4proc.c
+++ b/fs/nfs/nfs4proc.c
@@ -10082,8 +10082,13 @@ nfs4_layoutcommit_done(struct rpc_task *task, void *calldata)
 	 * A reclaim is sent by the state manager during recovery, which
 	 * decides what its outcome means for the data it covers.
 	 */
-	if (data->args.reclaim)
+	if (data->args.reclaim) {
+		if (task->tk_status == -NFS4ERR_DELAY) {
+			rpc_delay(task, NFS4_POLL_RETRY_MAX);
+			rpc_restart_call_prepare(task);
+		}
 		return;
+	}
 
 	switch (task->tk_status) { /* Just ignore these failures */
 	case -NFS4ERR_DELEG_REVOKED: /* layout was recalled */
diff --git a/fs/nfs/pnfs.c b/fs/nfs/pnfs.c
index d2ff78acbed9..d377b291cbed 100644
--- a/fs/nfs/pnfs.c
+++ b/fs/nfs/pnfs.c
@@ -919,6 +919,109 @@ pnfs_layout_bulk_destroy_byserver_locked(struct nfs_client *clp,
 	return 0;
 }
 
+/*
+ * Errors after which a reclaiming LAYOUTCOMMIT is sent again on the next
+ * pass of recovery, rather than taken as the server's refusal.
+ */
+static bool pnfs_layoutcommit_reclaim_again(int status)
+{
+	switch (status) {
+	/* nfs41_sequence_done() has scheduled the session's recovery. */
+	case -NFS4ERR_BADSESSION:
+	case -NFS4ERR_DEADSESSION:
+	case -NFS4ERR_BADSLOT:
+	case -NFS4ERR_SEQ_MISORDERED:
+	case -NFS4ERR_CONN_NOT_BOUND_TO_SESSION:
+	case -ENOMEM:
+	case -EAGAIN:
+	case -ETIMEDOUT:
+		return true;
+	}
+	return false;
+}
+
+/*
+ * Send one reclaiming LAYOUTCOMMIT. Returns 1 when the layout driver could
+ * fit only part of the writes into it and another has to follow, 0 when
+ * none are left, and a negative error otherwise.
+ */
+static int pnfs_layoutcommit_reclaim_one(struct inode *inode)
+{
+	struct pnfs_layoutdriver_type *ld = NFS_SERVER(inode)->pnfs_curr_ld;
+	struct nfs4_layoutcommit_data *data;
+	struct pnfs_layout_hdr *lo;
+	int status, more = 0;
+
+	data = kzalloc_obj(*data, GFP_NOFS);
+	if (!data)
+		return -ENOMEM;
+
+	spin_lock(&inode->i_lock);
+	lo = NFS_I(inode)->layout;
+	if (!lo || !pnfs_layout_is_valid(lo)) {
+		spin_unlock(&inode->i_lock);
+		kfree(data);
+		return 0;
+	}
+	nfs4_stateid_copy(&data->args.stateid, &lo->plh_stateid);
+	data->cred = get_cred(lo->plh_lc_cred);
+	spin_unlock(&inode->i_lock);
+
+	INIT_LIST_HEAD(&data->lseg_list);
+	data->args.inode = inode;
+	data->args.reclaim = true;
+	data->args.bitmask = NFS_SERVER(inode)->cache_consistency_bitmask;
+	nfs_fattr_init(&data->fattr);
+	data->res.fattr = &data->fattr;
+	data->res.server = NFS_SERVER(inode);
+
+	status = ld->prepare_layoutcommit(&data->args);
+	if (status == -ENOSPC) {
+		more = 1;
+	} else if (status) {
+		put_cred(data->cred);
+		kfree(data);
+		return status == -ENODATA ? 0 : status;
+	}
+
+	status = nfs4_proc_layoutcommit(data, true);
+	return status ? status : more;
+}
+
+/*
+ * Commit the writes made under a layout granted before the server
+ * restarted. The data is on the storage devices, but only a LAYOUTCOMMIT
+ * with loca_reclaim set, sent during the server's grace period, makes the
+ * server record where (RFC 8881, section 12.7.4), and once the layout is
+ * destroyed the layout driver no longer knows either.
+ *
+ * Returns -EAGAIN when recovery should try again. A server that refuses
+ * the reclaim has lost the data, which is recorded as a writeback error on
+ * the mapping for fsync() and close() to report.
+ */
+static int pnfs_layoutcommit_reclaim(struct inode *inode)
+{
+	struct pnfs_layoutdriver_type *ld = NFS_SERVER(inode)->pnfs_curr_ld;
+	int status;
+
+	if (!ld || !ld->prepare_layoutcommit)
+		return 0;
+
+	do {
+		status = pnfs_layoutcommit_reclaim_one(inode);
+	} while (status == 1);
+
+	if (!status)
+		return 0;
+	if (pnfs_layoutcommit_reclaim_again(status))
+		return -EAGAIN;
+	mapping_set_error(inode->i_mapping, -EIO);
+	pr_warn_ratelimited("NFS: %s refused to reclaim writes to inode %llu after a restart: %d\n",
+			    NFS_SERVER(inode)->nfs_client->cl_hostname,
+			    inode->i_ino, status);
+	return 0;
+}
+
 static int
 pnfs_layout_free_bulk_destroy_list(struct list_head *layout_list,
 				   enum pnfs_layout_destroy_mode mode)
@@ -926,6 +1029,7 @@ pnfs_layout_free_bulk_destroy_list(struct list_head *layout_list,
 	struct pnfs_layout_hdr *lo;
 	struct inode *inode;
 	LIST_HEAD(lseg_list);
+	bool again = false;
 	int ret = 0;
 
 	while (!list_empty(layout_list)) {
@@ -935,8 +1039,29 @@ pnfs_layout_free_bulk_destroy_list(struct list_head *layout_list,
 			lo->plh_inode->i_ino);
 		inode = lo->plh_inode;
 
-		pnfs_layoutcommit_inode(inode, false);
-
+		if (mode != PNFS_LAYOUT_REBOOT) {
+			pnfs_layoutcommit_inode(inode, false);
+		} else if (again || pnfs_layoutcommit_reclaim(inode) == -EAGAIN) {
+			/*
+			 * Keep the layout for the next pass: once it is
+			 * invalid, its writes can no longer be reclaimed.
+			 * Once one reclaim has to wait for that pass, so
+			 * does the rest.
+			 */
+			spin_lock(&inode->i_lock);
+			list_del_init(&lo->plh_bulk_destroy);
+			spin_unlock(&inode->i_lock);
+			pnfs_put_layout_hdr(lo);
+			nfs_iput_and_deactive(inode);
+			again = true;
+			ret = -EAGAIN;
+			continue;
+		}
+		/*
+		 * After a restart, the reclaim has committed the writes or
+		 * recorded their loss. An ordinary LAYOUTCOMMIT, with the
+		 * stateid from before the restart, can do neither.
+		 */
 		spin_lock(&inode->i_lock);
 		list_del_init(&lo->plh_bulk_destroy);
 		if (mode == PNFS_LAYOUT_FILE_BULK_RETURN) {
@@ -1054,6 +1179,10 @@ static int pnfs_layout_bulk_list_reboot(struct list_head *list)
 
 	list_for_each_entry(lo, list, plh_bulk_destroy) {
 		server = NFS_SERVER(lo->plh_inode);
+		/* Returning the layout ends the record of what it wrote. */
+		ret = pnfs_layoutcommit_reclaim(lo->plh_inode);
+		if (ret)
+			goto err;
 		ret = pnfs_layout_return_on_reboot(lo);
 		switch (ret) {
 		case 0:
@@ -1081,8 +1210,7 @@ int pnfs_layout_handle_reboot(struct nfs_client *clp)
 	pnfs_layout_build_recover_list_byclient(clp, &list);
 	if (!list_empty(&list))
 		ret = pnfs_layout_bulk_list_reboot(&list);
-	ret2 = pnfs_layout_do_destroy_byclid(clp, &list,
-					     PNFS_LAYOUT_INVALIDATE);
+	ret2 = pnfs_layout_do_destroy_byclid(clp, &list, PNFS_LAYOUT_REBOOT);
 	if (!ret)
 		ret = ret2;
 	return (ret == 0) ?  0 : -EAGAIN;
@@ -3741,7 +3869,9 @@ void pnfs_cleanup_layoutcommit(struct nfs4_layoutcommit_data *data)
 
 	if (nfss->pnfs_curr_ld->cleanup_layoutcommit)
 		nfss->pnfs_curr_ld->cleanup_layoutcommit(data);
-	pnfs_list_write_lseg_done(data->args.inode, &data->lseg_list);
+	/* A reclaim takes neither segments nor NFS_INO_LAYOUTCOMMITTING. */
+	if (!data->args.reclaim)
+		pnfs_list_write_lseg_done(data->args.inode, &data->lseg_list);
 }
 
 /*
diff --git a/fs/nfs/pnfs.h b/fs/nfs/pnfs.h
index bbe56b682dc0..8330cabaecb0 100644
--- a/fs/nfs/pnfs.h
+++ b/fs/nfs/pnfs.h
@@ -127,6 +127,7 @@ enum pnfs_layout_destroy_mode {
 	PNFS_LAYOUT_INVALIDATE = 0,
 	PNFS_LAYOUT_BULK_RETURN,
 	PNFS_LAYOUT_FILE_BULK_RETURN,
+	PNFS_LAYOUT_REBOOT,
 };
 
 struct nfs4_deviceid_node;
@@ -197,6 +198,12 @@ struct pnfs_layoutdriver_type {
 	int (*prepare_layoutreturn) (struct nfs4_layoutreturn_args *);
 
 	void (*cleanup_layoutcommit) (struct nfs4_layoutcommit_data *data);
+	/*
+	 * With args->reclaim set, for a LAYOUTCOMMIT with loca_reclaim set
+	 * after a server restart: encode every write made under the layout
+	 * that the server has not acknowledged, including those of a commit
+	 * still in flight, and return -ENODATA when there is none.
+	 */
 	int (*prepare_layoutcommit) (struct nfs4_layoutcommit_args *args);
 	int (*prepare_layoutstats) (struct nfs42_layoutstat_args *args);
 

-- 
Git-157)

