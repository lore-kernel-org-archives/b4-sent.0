From: Christoph Engelbert <me@noctarius.com>
Date: Mon, 07 Dec 2026 13:29:26 +0100
Subject: [PATCH v2 1/4] NFSv4.1: encode loca_reclaim in LAYOUTCOMMIT
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-pnfs-layoutcommit-reclaim-nfs-testing-v2-1-431666b0df15@noctarius.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=2914; i=me@noctarius.com;
 h=from:subject:message-id; bh=1y4X86YPr0aNaa/xs+9kFB7shXFD6lEi8KxHMf4wRw8=;
 b=owEBiQJ2/ZANAwAIAVhbnBNI3YM5AcsmYgBrFqav9m2VNYwr2pFSopCYAXNthwdF0yTwh7ZhG
 VQknkqfOYaJAk8EAAEIADkWIQS7rwhH2diBc7a5gYtYW5wTSN2DOQUCaxamrxsUgAAAAAAEAA5t
 YW51MiwyLjUrMS4xMiwwLDMACgkQWFucE0jdgzmFWhAAhMIwTT2b+5gXRwRVSEqI1c1DxjOnf6O
 wcSyQXnUIeBsucuhP6fpKPdqZdFq3S5wnjfTJySBsdFSwuIZ8BxKvr2CoAaOeugw+qVHHOWCWet
 0J8ACGk4ul61xVTwrlB8WvUX409MX7poh+kflXkQn//CqRWUmPf2BOMFOm1KfrgnlxIMyiGCSnb
 gzvsrT213/OxPFC1MIGypfD6IQWQwUWSAedPoet3pxygoH6BZNg0oRj2PFRwK/tjER3TDrcdtMe
 Q088vEaV/DFMWjSSbf1pEPobQ9wVPYpWVFJYdpqdo+4rqlezMJCNRXsGVxVn5/mt9llGAfajq03
 38jyteC4y5JPI5j/zZ7n7dGMQkxk9xHMHcZF3VhUBpAcc5fDCRqYDpgWOQ9PEZVDPqatjKDqjLi
 DatC6LheuzVJhU8nOISpYL5tsk79wwgnBKuImrj/kEL1HpsR0f7IGY+T8cPxB4DzKRLwrj3PPrT
 29se48fA05H2P1mayPI3mZ4FLUtNDof1K2MfvInpRfoJXKPezOjoYRu/fOWsv0VzyPcML91xV6y
 wUf52vExEjTvwdQkfU0jw0NxgXxa4XoYW7gLC1kkG6tOimAf9eG5busmy5RTdmiUrmvhhiK58Xr
 P68fsyTXZbFLRUJ8UCzGAWze61W4P8hat+SH/d02dRHMirkkhzZc=
X-Developer-Key: i=me@noctarius.com; a=openpgp;
 fpr=BBAF0847D9D88173B6B9818B585B9C1348DD8339
X-Endpoint-Received: by B4 Relay for me@noctarius.com/default with auth_id=1712
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

LAYOUTCOMMIT carries a reclaim flag for committing, during a server's
grace period, a layout that was granted before the server restarted
(RFC 8881, section 18.42.3). The client has always encoded it as
false.

Add a reclaim field to the arguments, encode it, and send a reclaiming
LAYOUTCOMMIT on a privileged slot, since it is sent by the state
manager while recovery is in progress. Its completion leaves the status
alone instead of ignoring or retrying errors, so that the state manager
can tell a refused reclaim from one that has to be sent again.

Nothing sets the field yet.

Reviewed-by: Christoph Hellwig <hch@lst.de>
Signed-off-by: Christoph Engelbert <me@noctarius.com>
---
 fs/nfs/nfs4proc.c       | 10 +++++++++-
 fs/nfs/nfs4xdr.c        |  2 +-
 include/linux/nfs_xdr.h |  1 +
 3 files changed, 11 insertions(+), 2 deletions(-)

diff --git a/fs/nfs/nfs4proc.c b/fs/nfs/nfs4proc.c
index 13f4e2570b73..bea74c922655 100644
--- a/fs/nfs/nfs4proc.c
+++ b/fs/nfs/nfs4proc.c
@@ -10078,6 +10078,13 @@ nfs4_layoutcommit_done(struct rpc_task *task, void *calldata)
 	if (!nfs41_sequence_done(task, &data->res.seq_res))
 		return;
 
+	/*
+	 * A reclaim is sent by the state manager during recovery, which
+	 * decides what its outcome means for the data it covers.
+	 */
+	if (data->args.reclaim)
+		return;
+
 	switch (task->tk_status) { /* Just ignore these failures */
 	case -NFS4ERR_DELEG_REVOKED: /* layout was recalled */
 	case -NFS4ERR_BADIOMODE:     /* no IOMODE_RW layout for range */
@@ -10180,7 +10187,8 @@ nfs4_proc_layoutcommit(struct nfs4_layoutcommit_data *data, bool sync)
 		task_setup_data.workqueue = nfsiod_workqueue;
 	}
 	nfs4_init_sequence(NFS_SERVER(data->args.inode)->nfs_client,
-			   &data->args.seq_args, &data->res.seq_res, 1, 0);
+			   &data->args.seq_args, &data->res.seq_res, 1,
+			   data->args.reclaim);
 	task = rpc_run_task(&task_setup_data);
 	if (IS_ERR(task))
 		return PTR_ERR(task);
diff --git a/fs/nfs/nfs4xdr.c b/fs/nfs/nfs4xdr.c
index c0971af20154..d4fa5c5e8207 100644
--- a/fs/nfs/nfs4xdr.c
+++ b/fs/nfs/nfs4xdr.c
@@ -2097,7 +2097,7 @@ encode_layoutcommit(struct xdr_stream *xdr,
 	/* Only whole file layouts */
 	p = xdr_encode_hyper(p, 0); /* offset */
 	p = xdr_encode_hyper(p, args->lastbytewritten + 1);	/* length */
-	*p = cpu_to_be32(0); /* reclaim */
+	*p = cpu_to_be32(args->reclaim);
 	encode_nfs4_stateid(xdr, &args->stateid);
 	if (args->lastbytewritten != U64_MAX) {
 		p = reserve_space(xdr, 20);
diff --git a/include/linux/nfs_xdr.h b/include/linux/nfs_xdr.h
index c0e29b4dfa62..0b98ca4d6ef6 100644
--- a/include/linux/nfs_xdr.h
+++ b/include/linux/nfs_xdr.h
@@ -315,6 +315,7 @@ struct nfs4_layoutcommit_args {
 	struct page *layoutupdate_page;
 	struct page **layoutupdate_pages;
 	__be32 *start_p;
+	bool reclaim;
 };
 
 struct nfs4_layoutcommit_res {

-- 
Git-157)

