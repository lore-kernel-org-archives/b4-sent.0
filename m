From: Alex Ainscow <aainscow@uk.ibm.com>
Date: Wed, 09 Dec 2026 09:32:42 +0000
Subject: [PATCH v2 3/8] libceph: don't carry a sparse read's chunk into the
 next message on msgr1
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-b4-libceph-revoke-fixes-v2-3-6708829b13db@uk.ibm.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796816706; l=2051;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=JV85oicnfTyCD2QGZYR5a5bJ52Jwnlkn0w/Pknwj15U=;
 b=sQo3vP846myISru8dpF5IHU08RmrdoeP7pdTGtjR6QFMfDlFvMkD8pAXhAK+ZJmCvY2fYAh6y
 hHhib//JwQmDtExHtywLQvNyl080cZ35k7+74oafmtvTAeGMGzAX0ly
X-Developer-Key: i=aainscow@uk.ibm.com; a=ed25519;
 pk=VlrkYHn/ahAgYEx7wjI3JQeBO/6/uCw4k8oYcEnn6dE=
X-Endpoint-Received: by B4 Relay for aainscow@uk.ibm.com/20261119 with auth_id=1568
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

While msgr1 reads a sparse read's extent count, extents or data length,
con->v1.in_sr_kvec points into the OSD session's sparse-read state, and
the next pass of read_partial_sparse_msg_data() goes on reading into it
before it asks for the next piece.  Nothing clears it when the message
is revoked or the connection faults in the middle of such a piece: the
next sparse reply on the connection is read into it first, after the
state has been reset and the extent array it may point into freed (by
finish_request() or osd_fault(), or by get_reply() once "libceph: reset
the sparse read state when a reply starts" moves the reset there).

When the piece left half-read is the extent array, the rest of it is
copied from the socket straight into the freed array: up to several KiB
of the next reply's data written into freed memory, which KASAN reports
in _copy_to_iter().  Otherwise the next reply is misread, with an
invalid extent map or data length, or an extent count so large that
allocating it fails.

Clear it whenever a message starts.

Found and fixed with the help of Claude Code, an AI coding assistant.

Fixes: d396f89db39a ("libceph: add sparse read support to msgr1")
Cc: stable@vger.kernel.org
Signed-off-by: Alex Ainscow <aainscow@uk.ibm.com>
Tested-by: Xiubo Li <xiubo.li@clyso.com>
Reviewed-by: Xiubo Li <xiubo.li@clyso.com>
---
 net/ceph/messenger_v1.c | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/net/ceph/messenger_v1.c b/net/ceph/messenger_v1.c
index ca898b88e23e..056fa3cd63f1 100644
--- a/net/ceph/messenger_v1.c
+++ b/net/ceph/messenger_v1.c
@@ -628,6 +628,9 @@ static int prepare_read_message(struct ceph_connection *con)
 	lockdep_assert_held(&con->mutex);
 	BUG_ON(con->in_msg != NULL);
 	con->v1.in_base_pos = 0;
+	/* a revoked message or a fault may have left a sparse read's chunk */
+	memset(&con->v1.in_sr_kvec, 0, sizeof(con->v1.in_sr_kvec));
+	con->v1.in_sr_len = 0;
 	con->in_front_crc = con->in_middle_crc = con->in_data_crc = 0;
 	return 0;
 }

-- 
Git-155)

