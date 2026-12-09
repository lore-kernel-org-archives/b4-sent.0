From: Alex Ainscow <aainscow@uk.ibm.com>
Date: Wed, 09 Dec 2026 09:32:41 +0000
Subject: [PATCH v2 2/8] libceph: count each piece of a sparse read extent
 once on msgr2
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-b4-libceph-revoke-fixes-v2-2-6708829b13db@uk.ibm.com>
References: <20261209-b4-libceph-revoke-fixes-v2-0-6708829b13db@uk.ibm.com>
In-Reply-To: <20261209-b4-libceph-revoke-fixes-v2-0-6708829b13db@uk.ibm.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Xiubo Li <xiubo.li@clyso.com>, Viacheslav Dubeyko <slava@dubeyko.com>
Cc: Jeff Layton <jlayton@kernel.org>, Milind Changire <mchangir@redhat.com>, 
 Chris J Arges <carges@cloudflare.com>, 
 Andrew DeMaria <ademaria@cloudflare.com>, ceph-devel@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Yiming Zhu <zhuyiming@kuaishou.com>, 
 stable@vger.kernel.org, Alex Ainscow <aainscow@uk.ibm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796816706; l=2269;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=WQtXLL+LmrBjn14CFLTp1ftnxb9SYM708s8TrVYIoKI=;
 b=o42aqZo5CUtOCAqAMvjTcQ9ki7Y3mmWOyn6mb2yh8RnOr7BzP96afeqOg1NB3TT29PDGWOFv0
 tvaMvPtybUGBgM+tg2cddSmbmO0OJehdigqbjxdRBvxBq/8zqOgLVDj
X-Developer-Key: i=aainscow@uk.ibm.com; a=ed25519;
 pk=VlrkYHn/ahAgYEx7wjI3JQeBO/6/uCw4k8oYcEnn6dE=
X-Endpoint-Received: by B4 Relay for aainscow@uk.ibm.com/20261119 with auth_id=1568
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

prepare_sparse_read_cont() receives an extent into the message's data a
piece at a time, a page at most, but takes the whole extent off
data_len_remain when it sets up the first piece, and each later piece
again.  Only a revoke reads data_len_remain: it skips the piece being
received, data_len_remain and the epilogue.  A reply revoked during an
extent of several pages is skipped by too little: the next frame is
looked for in the data, or, further into the extent, by a negative count
that iov_iter_discard() takes as huge, and the connection
discards all that the OSD sends from then on, keepalive acks included,
until it is reset.

Take off only the piece that is set up, as is done for the pieces after
the first.  And don't warn about a revoke while a sparse read's extent
count, extents or data length are being received into a kvec: the count
is right there as well.

Found and fixed with the help of Claude Code, an AI coding assistant.

Fixes: ec3bc567eac1 ("libceph: new sparse_read op, support sparse reads on msgr2 crc codepath")
Cc: stable@vger.kernel.org
Signed-off-by: Alex Ainscow <aainscow@uk.ibm.com>
Reviewed-by: Xiubo Li <xiubo.li@clyso.com>
---
 net/ceph/messenger_v2.c | 7 +++++--
 1 file changed, 5 insertions(+), 2 deletions(-)

diff --git a/net/ceph/messenger_v2.c b/net/ceph/messenger_v2.c
index bbfd89dfee34..3e57db6e3e69 100644
--- a/net/ceph/messenger_v2.c
+++ b/net/ceph/messenger_v2.c
@@ -2088,7 +2088,8 @@ static int prepare_sparse_read_cont(struct ceph_connection *con)
 		bv.bv_offset = 0;
 	}
 	set_in_bvec(con, &bv);
-	con->v2.data_len_remain -= ret;
+	/* the first piece of the extent: the others follow above */
+	con->v2.data_len_remain -= bv.bv_len;
 	return ret;
 }
 
@@ -3915,7 +3916,9 @@ static void revoke_at_prepare_sparse_data(struct ceph_connection *con)
 	lockdep_assert_held(&con->mutex);
 	WARN_ON(con_secure(con));
 	WARN_ON(!data_len(con->in_msg));
-	WARN_ON(!iov_iter_is_bvec(&con->v2.in_iter));
+	/* a kvec while a sparse op's extents and lengths come */
+	WARN_ON(!iov_iter_is_bvec(&con->v2.in_iter) &&
+		!iov_iter_is_kvec(&con->v2.in_iter));
 	resid = iov_iter_count(&con->v2.in_iter);
 	dout("%s con %p resid %d\n", __func__, con, resid);
 

-- 
Git-155)

