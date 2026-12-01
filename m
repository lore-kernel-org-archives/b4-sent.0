From: Christoph Engelbert <me@noctarius.com>
Date: Tue, 01 Dec 2026 15:18:37 +0100
Subject: [PATCH 3/4] pNFS: reclaim uncommitted layout writes after a server
 restart
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-pnfs-layoutcommit-reclaim-nfs-testing-v1-3-d2b7dff70c94@noctarius.com>
References: <20261201-pnfs-layoutcommit-reclaim-nfs-testing-v1-0-d2b7dff70c94@noctarius.com>
In-Reply-To: <20261201-pnfs-layoutcommit-reclaim-nfs-testing-v1-0-d2b7dff70c94@noctarius.com>
To: Trond Myklebust <trondmy@kernel.org>, Anna Schumaker <anna@kernel.org>
Cc: linux-nfs@vger.kernel.org, 
 Benjamin Coddington <bcodding@hammerspace.com>, 
 Christoph Hellwig <hch@lst.de>, Chuck Lever <cel@kernel.org>, 
 Christoph Engelbert <me@noctarius.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=8308; i=me@noctarius.com;
 h=from:subject:message-id; bh=Gd1SacRsXv74sFiS2PUWYF9YBPC8vHoPLzr3ygRgIGE=;
 b=owEBiQJ2/ZANAwAIAVhbnBNI3YM5AcsmYgBrDtdFzPld9c75p6BR4BZVsHcjXQDNOmQUmPoQO
 glneCbDsBSJAk8EAAEIADkWIQS7rwhH2diBc7a5gYtYW5wTSN2DOQUCaw7XRRsUgAAAAAAEAA5t
 YW51MiwyLjUrMS4xMiwwLDMACgkQWFucE0jdgzmV6RAAgZ4IZWFu3OU7uLJ2j6Q5G1ypdOCRIZL
 yS5DvV53ihAnf+L8ABMRg4QZVim0jG30tBTSkYVbrm/6HiT6JQEm8q1I+vVqlR+mBoOZVUVrOUR
 zVhSDlBgqWpOhEIYkR+cvizeY/jX8jKG26OSPZLNdfqUYjqSb6jfsU45vLjM9bjSdXw3MahVIm4
 kRWz/fMFi5IfB2NEXzT0GsO5X42ukn5GkKvJbfM7CVBJqB4wX2Z5qHr8GL5ukMEFw+dL9SNXVzu
 PBL8/0NhSUjz6ZluDj8vtK1w0fEQHfvwEfZkxNQZ4PvnJ/HS6JBRoqH6SDmhTjkRV8LsuYd4HGJ
 ATlmIbUeY7YRQ2GEEDdH29UY3te3YPpUDa+w3vfe5DHwyC6OBAambl9nmpwBWqoz/krDUkr2cLe
 laAlBZXGjGoMHo7K4nj7OY/yXLthETZClV9YM2mBwhym1QRqu/mj2S5k6hsjBrqWH49tuc4cNmy
 60YkzzrFQvGr9qZohW67Jsqhvk62TxFQe5FPDHj2A6dExc5/QBFOtEW4swnVDsHKOmsxEY2osGg
 +Xj0P1Tv/zo22teBViPBE846Y6xN9rWm1eJoBXLclS8KuFxCVGHcU+G4ZKlcZZmiOP99H4550Rb
 nqMdd4W1DKledzjwFR+JDMztgFIUyu97SllUBdgg3+ihZRoAy47M=
X-Developer-Key: i=me@noctarius.com; a=openpgp;
 fpr=BBAF0847D9D88173B6B9818B585B9C1348DD8339
X-Endpoint-Received: by B4 Relay for me@noctarius.com/default with auth_id=1712
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A client that wrote to the storage devices through a layout, and had
not committed the layout when the metadata server restarted, has data
on the devices that the server does not know about. On a block or SCSI
layout it sits in blocks the server allocated as unwritten, which every
other client reads as zeros. The writer finds out only if a
LAYOUTCOMMIT it sends after the restart fails.
RFC 8881, section 12.7.4 gives a LAYOUTCOMMIT with loca_reclaim set,
sent during the server's grace period, as the only way to recover it.

The client never sends one. On a restart, pnfs_layout_handle_reboot()
returns and invalidates the layouts, and the layout driver's record of
what was written under them goes with them.

Add a prepare_layoutcommit_reclaim operation for layout drivers that
can say which writes the server has not acknowledged, and send a
reclaiming LAYOUTCOMMIT from pnfs_layout_handle_reboot(), which runs in
the state manager after the opens are reclaimed and before
RECLAIM_COMPLETE, for every layout before it is returned or
invalidated. The reclaim does not take NFS_INO_LAYOUTCOMMITTING: a
commit sent before the restart may still hold it, waiting for the
recovery this runs in.

An error that leaves the server unasked keeps the layout and retries
recovery. A server that refuses the reclaim has lost the data, which is
recorded as a writeback error on the mapping, so that the next fsync()
or close() reports it instead of returning 0.

Fixes: 863a3c6c686d ("NFSv4.1: layoutcommit")
Signed-off-by: Christoph Engelbert <me@noctarius.com>
---
 fs/nfs/pnfs.c | 130 ++++++++++++++++++++++++++++++++++++++++++++++++++++++++--
 fs/nfs/pnfs.h |   8 ++++
 2 files changed, 135 insertions(+), 3 deletions(-)

diff --git a/fs/nfs/pnfs.c b/fs/nfs/pnfs.c
index d2ff78acbed9..f0906f27f99c 100644
--- a/fs/nfs/pnfs.c
+++ b/fs/nfs/pnfs.c
@@ -919,6 +919,110 @@ pnfs_layout_bulk_destroy_byserver_locked(struct nfs_client *clp,
 	return 0;
 }
 
+/*
+ * Errors after which a reclaiming LAYOUTCOMMIT is sent again on the next
+ * pass of recovery, rather than taken as the server's refusal.
+ */
+static bool pnfs_layoutcommit_reclaim_again(int status)
+{
+	switch (status) {
+	case -NFS4ERR_DELAY:
+	case -NFS4ERR_BADSESSION:
+	case -NFS4ERR_DEADSESSION:
+	case -NFS4ERR_BADSLOT:
+	case -NFS4ERR_SEQ_MISORDERED:
+	case -NFS4ERR_CONN_NOT_BOUND_TO_SESSION:
+	case -NFS4ERR_STALE_CLIENTID:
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
+	status = ld->prepare_layoutcommit_reclaim(&data->args);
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
+	if (!ld || !ld->prepare_layoutcommit_reclaim)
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
@@ -935,6 +1039,21 @@ pnfs_layout_free_bulk_destroy_list(struct list_head *layout_list,
 			lo->plh_inode->i_ino);
 		inode = lo->plh_inode;
 
+		if (mode == PNFS_LAYOUT_REBOOT &&
+		    pnfs_layoutcommit_reclaim(inode) == -EAGAIN) {
+			/*
+			 * Keep the layout for the next pass: once it is
+			 * invalid, its writes can no longer be reclaimed.
+			 */
+			spin_lock(&inode->i_lock);
+			list_del_init(&lo->plh_bulk_destroy);
+			spin_unlock(&inode->i_lock);
+			pnfs_put_layout_hdr(lo);
+			nfs_iput_and_deactive(inode);
+			ret = -EAGAIN;
+			continue;
+		}
+
 		pnfs_layoutcommit_inode(inode, false);
 
 		spin_lock(&inode->i_lock);
@@ -1054,6 +1173,10 @@ static int pnfs_layout_bulk_list_reboot(struct list_head *list)
 
 	list_for_each_entry(lo, list, plh_bulk_destroy) {
 		server = NFS_SERVER(lo->plh_inode);
+		/* Returning the layout ends the record of what it wrote. */
+		ret = pnfs_layoutcommit_reclaim(lo->plh_inode);
+		if (ret)
+			goto err;
 		ret = pnfs_layout_return_on_reboot(lo);
 		switch (ret) {
 		case 0:
@@ -1081,8 +1204,7 @@ int pnfs_layout_handle_reboot(struct nfs_client *clp)
 	pnfs_layout_build_recover_list_byclient(clp, &list);
 	if (!list_empty(&list))
 		ret = pnfs_layout_bulk_list_reboot(&list);
-	ret2 = pnfs_layout_do_destroy_byclid(clp, &list,
-					     PNFS_LAYOUT_INVALIDATE);
+	ret2 = pnfs_layout_do_destroy_byclid(clp, &list, PNFS_LAYOUT_REBOOT);
 	if (!ret)
 		ret = ret2;
 	return (ret == 0) ?  0 : -EAGAIN;
@@ -3741,7 +3863,9 @@ void pnfs_cleanup_layoutcommit(struct nfs4_layoutcommit_data *data)
 
 	if (nfss->pnfs_curr_ld->cleanup_layoutcommit)
 		nfss->pnfs_curr_ld->cleanup_layoutcommit(data);
-	pnfs_list_write_lseg_done(data->args.inode, &data->lseg_list);
+	/* A reclaim takes neither segments nor NFS_INO_LAYOUTCOMMITTING. */
+	if (!data->args.reclaim)
+		pnfs_list_write_lseg_done(data->args.inode, &data->lseg_list);
 }
 
 /*
diff --git a/fs/nfs/pnfs.h b/fs/nfs/pnfs.h
index bbe56b682dc0..b4d212e990cd 100644
--- a/fs/nfs/pnfs.h
+++ b/fs/nfs/pnfs.h
@@ -127,6 +127,7 @@ enum pnfs_layout_destroy_mode {
 	PNFS_LAYOUT_INVALIDATE = 0,
 	PNFS_LAYOUT_BULK_RETURN,
 	PNFS_LAYOUT_FILE_BULK_RETURN,
+	PNFS_LAYOUT_REBOOT,
 };
 
 struct nfs4_deviceid_node;
@@ -198,6 +199,13 @@ struct pnfs_layoutdriver_type {
 
 	void (*cleanup_layoutcommit) (struct nfs4_layoutcommit_data *data);
 	int (*prepare_layoutcommit) (struct nfs4_layoutcommit_args *args);
+	/*
+	 * As prepare_layoutcommit, for a LAYOUTCOMMIT with loca_reclaim set
+	 * after a server restart: encode every write made under the layout
+	 * that the server has not acknowledged, including those of a commit
+	 * still in flight. Returns -ENODATA when there is none.
+	 */
+	int (*prepare_layoutcommit_reclaim) (struct nfs4_layoutcommit_args *args);
 	int (*prepare_layoutstats) (struct nfs42_layoutstat_args *args);
 
 	void (*cancel_io)(struct pnfs_layout_segment *lseg,

-- 
Git-157)

