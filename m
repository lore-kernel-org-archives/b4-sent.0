From: Christoph Engelbert <me@noctarius.com>
Date: Tue, 01 Dec 2026 15:18:35 +0100
Subject: [PATCH 1/4] NFSv4.1: encode loca_reclaim in LAYOUTCOMMIT
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-pnfs-layoutcommit-reclaim-nfs-testing-v1-1-d2b7dff70c94@noctarius.com>
References: <20261201-pnfs-layoutcommit-reclaim-nfs-testing-v1-0-d2b7dff70c94@noctarius.com>
In-Reply-To: <20261201-pnfs-layoutcommit-reclaim-nfs-testing-v1-0-d2b7dff70c94@noctarius.com>
To: Trond Myklebust <trondmy@kernel.org>, Anna Schumaker <anna@kernel.org>
Cc: linux-nfs@vger.kernel.org, 
 Benjamin Coddington <bcodding@hammerspace.com>, 
 Christoph Hellwig <hch@lst.de>, Chuck Lever <cel@kernel.org>, 
 Christoph Engelbert <me@noctarius.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=2869; i=me@noctarius.com;
 h=from:subject:message-id; bh=Reuxf4sQDMEK6YHebHPMX2JM+s7YT06G6a0B7V8g6KE=;
 b=owEBiQJ2/ZANAwAIAVhbnBNI3YM5AcsmYgBrDtdCEfLxu+2QYj6lLLEXqfZpfGA6rUugY2mjz
 u07kYpK4LGJAk8EAAEIADkWIQS7rwhH2diBc7a5gYtYW5wTSN2DOQUCaw7XQhsUgAAAAAAEAA5t
 YW51MiwyLjUrMS4xMiwwLDMACgkQWFucE0jdgzn3wA/8Cm0Si+SNcZlXMpXyA+UxvxI71lLvt+r
 7FK41d0CTbP9y/aTEjG88Z8x2TvwBhFygcZwG5/N4S+nYMwIZ/pS1rq9F1jLd58YAkB41FHQ8Km
 j+lOW0Ev4Z1VxrONhA6Z4r/0ovifx5lb3te8bX+EE7RMnBHW9EFuTTVCakb942qsT1nZfxX2jW0
 Ye4A7Pr+1eJ7JH/fNZYXysOA10DJp5tnrbWlxiP3JGc6IDrlXJj5rRWoQWgoWSpX+mhOjbLmOys
 Y7SNGP8T7m2g88rP0MPcb3UDkm9H2Ib1HfUGsvP2HN38/2ppYIua89EUjHCrxpfFokxnfZrTtzy
 X5quCTHnR8hzWHKSNyqvYqUz4Sb5D16LDE7l3lQ/IxDiT1YUPmsm/oQpLcp9EJupPRfAmWxmaO+
 Ki33bKkft9M+8uJQlouFimM01d5CPZjYiOHfDe9NhDUe28DYxm0oh1/qz2IAC4kRW+rU9wd1hI5
 FLRqd8HHP5gIXO2EgDew4Cm7uBoWoA2pSv1L1aIKlGUHbuzqj83pmZHH8ylUAy3QYzDOuZsEMl6
 on7Cy0dCNvVbWq7gJMnB+Og0rWzhI7Wm4kHaUMyexqX8fDkX91Yok4Zg4pFNgkRSRQVo/k/xJY9
 1U5HNF+7uuSRCljUUX0QkY/Zea1/GMZzEXj6j6xgekS6cZWwj38I=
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

