From: Christoph Engelbert <me@noctarius.com>
Date: Mon, 07 Dec 2026 13:29:27 +0100
Subject: [PATCH v2 2/4] NFSv4.1: retry a LAYOUTCOMMIT refused with
 NFS4ERR_GRACE
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-pnfs-layoutcommit-reclaim-nfs-testing-v2-2-431666b0df15@noctarius.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1578; i=me@noctarius.com;
 h=from:subject:message-id; bh=UqM71l9okTxeC7VzAW2Je5SodH42pA8OE7Mu/o+jqEk=;
 b=owEBiQJ2/ZANAwAIAVhbnBNI3YM5AcsmYgBrFqawDofSe0vjSMmPi4/TnmQSNJjHDteFP3Glg
 Xt88xYhqXKJAk8EAAEIADkWIQS7rwhH2diBc7a5gYtYW5wTSN2DOQUCaxamsBsUgAAAAAAEAA5t
 YW51MiwyLjUrMS4xMiwwLDMACgkQWFucE0jdgzkuNw//egdejZMcLJngNwwSIL+KpwXOeHvWxHe
 BfkNxPW1dUhGvPzuJ8joyifu2qXyEhM/G6HjWqxjWaMSMsZVckXWB3Dq8mAdyY5ESlOkeG5radb
 zpSjeCVxZN0aH/2QaPzY19UE9j99rVVudxXRu9t0e865XA01HgBbjsJlquESenxFOWcLBWpcze/
 0PhBkmwXMu5ziVmRsjR5pM339+JnSwvWp9qan72e+YL1mU+S9bm8gy8+IyqfcUhD5S1ainQiLCO
 KtMdWXttSZOpTB4qEacv8a92EdmRkapZVWyGztESzjsNB3xgLZlvy5QSORBOUNuCQ/jFhCmZX2g
 zp8IryCZAelSHD/Dp2A8/hLIV4qjjQPBeVS/AA4xWVxbBHfCTI+W9qoRaYCAApU7hcy8N/36+p0
 TTpHi+lRZ+9m5kLmayuaKOxIbBXveandhARBnLPOUxmpFQocObtJGxGuxTltv8xJCcjYofWUH22
 UUfOaSNICDuGp7WUNc6NGwHZ6aJQpzPisjEW+VPxvQGQwtY1Jw2bv3iFf5R+uwfFRH6+EQgjtul
 yDfJq7uX9dpFIACbo26xlaunRlr17Oh7NROi9bR7pnBG9V8nKY8JTNdgU8vycY0QxKILhWzpZ3B
 8KISnMefNVglM9MdRV1D3vdi6RdZalzORGU1lHH7GvxaYrH8AYWY=
X-Developer-Key: i=me@noctarius.com; a=openpgp;
 fpr=BBAF0847D9D88173B6B9818B585B9C1348DD8339
X-Endpoint-Received: by B4 Relay for me@noctarius.com/default with auth_id=1712
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A server in its grace period refuses a LAYOUTCOMMIT that does not set
loca_reclaim with NFS4ERR_GRACE. nfs4_layoutcommit_done() ignores that
error, so the commit is never sent again. Commit f770d34f7112
("pnfs/blocklayout: report data lost to a failed LAYOUTCOMMIT") made the
block layout put the extents back and record -EIO, so fsync() and
close() now fail for data that a commit after the grace period would
have recorded. Before that commit, they returned 0 while the server
still had the blocks as unwritten.

NFS4ERR_GRACE asks the client to try again later, so take the generic
error path, which delays and retries the commit as it does for
NFS4ERR_DELAY. A commit of a layout granted before the restart is sent
as a reclaim by the state manager before the grace period ends.

Fixes: e59d27e05a64 ("NFSv4.1: Fix layoutcommit error handling")
Reviewed-by: Christoph Hellwig <hch@lst.de>
Signed-off-by: Christoph Engelbert <me@noctarius.com>
---
 fs/nfs/nfs4proc.c | 1 -
 1 file changed, 1 deletion(-)

diff --git a/fs/nfs/nfs4proc.c b/fs/nfs/nfs4proc.c
index bea74c922655..ea7bf329771e 100644
--- a/fs/nfs/nfs4proc.c
+++ b/fs/nfs/nfs4proc.c
@@ -10089,7 +10089,6 @@ nfs4_layoutcommit_done(struct rpc_task *task, void *calldata)
 	case -NFS4ERR_DELEG_REVOKED: /* layout was recalled */
 	case -NFS4ERR_BADIOMODE:     /* no IOMODE_RW layout for range */
 	case -NFS4ERR_BADLAYOUT:     /* no layout */
-	case -NFS4ERR_GRACE:	    /* loca_recalim always false */
 		task->tk_status = 0;
 		break;
 	case -NFS4ERR_OLD_STATEID: {

-- 
Git-157)

