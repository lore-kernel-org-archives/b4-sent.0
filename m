From: Daejun Park <daejun7.park@samsung.com>
Date: Wed, 23 Dec 2026 18:24:07 +0900
Subject: [PATCH 3/3] nfsd: ask again when a layout recall gets
 NFS4ERR_RETRY_UNCACHED_REP
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-nfsd-layout-recall-lost-v1-3-8ba00d1a531e@samsung.com>
References: <20261223-nfsd-layout-recall-lost-v1-0-8ba00d1a531e@samsung.com>
In-Reply-To: <20261223-nfsd-layout-recall-lost-v1-0-8ba00d1a531e@samsung.com>
To: Chuck Lever <cel@kernel.org>, Jeff Layton <jlayton@kernel.org>, 
 NeilBrown <neil@brown.name>, Olga Kornievskaia <okorniev@redhat.com>, 
 Dai Ngo <Dai.Ngo@oracle.com>, Tom Talpey <tom@talpey.com>
Cc: Christoph Hellwig <hch@lst.de>, linux-nfs@vger.kernel.org, 
 linux-kernel@vger.kernel.org, pdaejun@gmail.com, 
 Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798017844; l=2305;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=/ij2a29nShEkiz1PO2VmLTT0d2RepftBPPol1v194ko=;
 b=t+AecYF9xCPEqK3jnYiALiNViljKsT++cxiDyRSi5L7dPkqHPzlQMj54BV9yhvkRfPl5Ie5H8
 1SGrMwWvSFSD/Gu5yeuI2yBcYZzKO1s8gXaMIzuenA1wkJLCf8aBwcq
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the reply to a layout recall is lost, nfsd sends the recall again
with the same slot sequence ID, and the client answers
NFS4ERR_RETRY_UNCACHED_REP. nfsd4_cb_layout_done() takes this for a
client that does not respond, fences it and drops the layout. With the
default lease time, a client that stalls for 20 seconds is enough.

The error does not say what the client answered, or that it has seen
this recall: another callback can use the slot and sequence ID first.
CB_SEQUENCE itself succeeded, so the next request on the slot is a new
one. Ask again, as for NFS4ERR_DELAY, for up to two lease periods.

This needs the previous patch: nfsd marks the backchannel faulty when no
reply comes, and a Linux client then replaces its session. A recall that
finds no backchannel at that time would drop the layout without a fence.

Fixes: 43b02dba110e ("NFSD: Retransmit callbacks after client reconnects")
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
Tested by stopping a client VM for 20 seconds in the middle of its
O_DIRECT writes, and truncating the file on the server. The base ran the
fence script, which only logged, in 8 of 8 runs, and the client wrote to
freed blocks in 7. This series had neither in 8 runs.

Dai Ngo posted a patch for this error in 2025, which ended the recall.
This one keeps the layout until the client has answered:
https://lore.kernel.org/linux-nfs/20251101185220.663905-3-dai.ngo@oracle.com/

Other callbacks still end on this error. The laundromat revokes a
delegation whose CB_RECALL ended this way.
---
 fs/nfsd/nfs4layouts.c | 6 ++++++
 1 file changed, 6 insertions(+)

diff --git a/fs/nfsd/nfs4layouts.c b/fs/nfsd/nfs4layouts.c
index e3bf39d628f..d7930799f44 100644
--- a/fs/nfsd/nfs4layouts.c
+++ b/fs/nfsd/nfs4layouts.c
@@ -1010,6 +1010,12 @@ nfsd4_cb_layout_done(struct nfsd4_callback *cb, struct rpc_task *task)
 			trace_nfsd_layout_recall_new_seqid(&ls->ls_recall_sid);
 		}
 		fallthrough;
+	case -NFS4ERR_RETRY_UNCACHED_REP:
+		/*
+		 * The client has seen this slot sequence ID before. That may
+		 * have been this recall, whose reply was lost, or another
+		 * callback. Ask again with the next slot sequence ID.
+		 */
 	case -NFS4ERR_DELAY:
 	case 0:
 		if (!task->tk_status)

-- 
2.43.0

