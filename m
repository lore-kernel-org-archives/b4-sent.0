From: Alex Ainscow <aainscow@uk.ibm.com>
Date: Mon, 07 Dec 2026 22:59:54 +0000
Subject: [PATCH 4/8] libceph: skip only the rest of a revoked message on
 msgr1
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-b4-libceph-revoke-fixes-v1-4-9afe8acaf610@uk.ibm.com>
References: <20261207-b4-libceph-revoke-fixes-v1-0-9afe8acaf610@uk.ibm.com>
In-Reply-To: <20261207-b4-libceph-revoke-fixes-v1-0-9afe8acaf610@uk.ibm.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Xiubo Li <xiubo.li@clyso.com>, Viacheslav Dubeyko <slava@dubeyko.com>
Cc: Jeff Layton <jlayton@kernel.org>, Milind Changire <mchangir@redhat.com>, 
 Chris J Arges <carges@cloudflare.com>, 
 Andrew DeMaria <ademaria@cloudflare.com>, ceph-devel@vger.kernel.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Alex Ainscow <aainscow@uk.ibm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796684581; l=5210;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=wkR+XHL5+Ia8icu6cHe/YPvWwOFPk9I9vRj1MT4aH14=;
 b=+u6m486gBGol8CJichDyUK3AgCxTJgdZGIRkidZVB0UxkVbnbGNNBzsQNQY96jrjscTOgnfGH
 +uZCPScNxcZCPZvdKTJ5+3xltuVs8PwrdMz7kF5AMYjx9ue5zKTZvi3
X-Developer-Key: i=aainscow@uk.ibm.com; a=ed25519;
 pk=VlrkYHn/ahAgYEx7wjI3JQeBO/6/uCw4k8oYcEnn6dE=
X-Endpoint-Received: by B4 Relay for aainscow@uk.ibm.com/20261119 with auth_id=1568
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ceph_con_v1_revoke_incoming() skips what it takes to be left of the
message: in_base_pos less the lengths of the header, front, middle,
data and footer.  But in_base_pos counts the header and the footer only;
the front and the middle are counted in their kvecs, the data in its
cursor.  A message revoked after any of its front has come is skipped
by all of its front, middle and data again: the connection reads its
next tag from the middle of a later frame and faults, or, if the OSD
has no more to send, waits for bytes to skip, keepalive acks included,
until the session is reset.  A revoke during the footer skips the whole
message once more.

Count the bytes of a message's data that have been read, as a sparse
read's pieces have no cursor that would tell, and skip what is left of
the front, middle, data and footer.  Use sizeof_footer(): a peer without
MSG_AUTH sends the old footer.

Found and fixed with the help of Claude Code, an AI coding assistant.

Fixes: 0d59ab81c3d3 ("ceph: keep reserved replies on the request structure")
Cc: stable@vger.kernel.org
Signed-off-by: Alex Ainscow <aainscow@uk.ibm.com>
---
 include/linux/ceph/messenger.h |  1 +
 net/ceph/messenger_v1.c        | 36 +++++++++++++++++++++++++++---------
 2 files changed, 28 insertions(+), 9 deletions(-)

diff --git a/include/linux/ceph/messenger.h b/include/linux/ceph/messenger.h
index 89302b71ece4..47abfe624be6 100644
--- a/include/linux/ceph/messenger.h
+++ b/include/linux/ceph/messenger.h
@@ -342,6 +342,7 @@ struct ceph_connection_v1_info {
 	struct ceph_msg_connect_reply in_reply;
 
 	int in_base_pos;     /* bytes read */
+	int in_data_recvd;   /* bytes of the message's data read */
 
 	/* sparse reads */
 	struct kvec in_sr_kvec; /* current location to receive into */
diff --git a/net/ceph/messenger_v1.c b/net/ceph/messenger_v1.c
index 056fa3cd63f1..97834245321f 100644
--- a/net/ceph/messenger_v1.c
+++ b/net/ceph/messenger_v1.c
@@ -628,6 +628,7 @@ static int prepare_read_message(struct ceph_connection *con)
 	lockdep_assert_held(&con->mutex);
 	BUG_ON(con->in_msg != NULL);
 	con->v1.in_base_pos = 0;
+	con->v1.in_data_recvd = 0;
 	/* a revoked message or a fault may have left a sparse read's chunk */
 	memset(&con->v1.in_sr_kvec, 0, sizeof(con->v1.in_sr_kvec));
 	con->v1.in_sr_len = 0;
@@ -1076,6 +1077,7 @@ static int read_partial_sparse_msg_extent(struct ceph_connection *con, u32 *crc)
 		ret = ceph_tcp_recvpage(con->sock, rpage, (int)off, len);
 		if (ret <= 0)
 			return ret;
+		con->v1.in_data_recvd += ret;
 		*crc = ceph_crc32c_page(*crc, rpage, off, ret);
 		ceph_msg_data_advance(cursor, (size_t)ret);
 		cursor->sr_resid -= ret;
@@ -1098,13 +1100,18 @@ static int read_partial_sparse_msg_data(struct ceph_connection *con)
 		crc = con->in_data_crc;
 
 	while (cursor->total_resid) {
-		if (con->v1.in_sr_kvec.iov_base)
+		if (con->v1.in_sr_kvec.iov_base) {
+			size_t got = con->v1.in_sr_kvec.iov_len;
+
 			ret = read_partial_message_chunk(con,
 							 &con->v1.in_sr_kvec,
 							 con->v1.in_sr_len,
 							 &crc);
-		else if (cursor->sr_resid > 0)
+			con->v1.in_data_recvd += con->v1.in_sr_kvec.iov_len -
+						 got;
+		} else if (cursor->sr_resid > 0) {
 			ret = read_partial_sparse_msg_extent(con, &crc);
+		}
 		if (ret <= 0)
 			break;
 
@@ -1153,6 +1160,7 @@ static int read_partial_msg_data(struct ceph_connection *con)
 			return ret;
 		}
 
+		con->v1.in_data_recvd += ret;
 		if (do_datacrc)
 			crc = ceph_crc32c_page(crc, page, page_offset, ret);
 		ceph_msg_data_advance(cursor, (size_t)ret);
@@ -1195,6 +1203,7 @@ static int read_partial_msg_data_bounce(struct ceph_connection *con)
 			return ret;
 		}
 
+		con->v1.in_data_recvd += ret;
 		crc = crc32c(crc, page_address(con->bounce_page), ret);
 		memcpy_to_page(page, off, page_address(con->bounce_page), ret);
 
@@ -1674,19 +1683,28 @@ void ceph_con_v1_revoke(struct ceph_connection *con, struct ceph_msg *msg)
 
 void ceph_con_v1_revoke_incoming(struct ceph_connection *con)
 {
+	struct ceph_msg *m = con->in_msg;
 	unsigned int front_len = le32_to_cpu(con->v1.in_hdr.front_len);
 	unsigned int middle_len = le32_to_cpu(con->v1.in_hdr.middle_len);
 	unsigned int data_len = le32_to_cpu(con->v1.in_hdr.data_len);
+	int hdr_len = sizeof(struct ceph_msg_header);
+	int left;
 
 	lockdep_assert_held(&con->mutex);
 
-	/* skip rest of message */
-	con->v1.in_base_pos = con->v1.in_base_pos -
-			sizeof(struct ceph_msg_header) -
-			front_len -
-			middle_len -
-			data_len -
-			sizeof(struct ceph_msg_footer);
+	/*
+	 * Skip the rest of the message.  in_base_pos counts the header and
+	 * the footer only: the front, the middle and the data are counted
+	 * where they are read.
+	 */
+	if (con->v1.in_base_pos > hdr_len) {
+		left = sizeof_footer(con) - (con->v1.in_base_pos - hdr_len);
+	} else {
+		left = front_len - m->front.iov_len +
+		       middle_len - (m->middle ? m->middle->vec.iov_len : 0) +
+		       data_len - con->v1.in_data_recvd + sizeof_footer(con);
+	}
+	con->v1.in_base_pos = -left;
 
 	con->v1.in_tag = CEPH_MSGR_TAG_READY;
 	con->in_seq++;

-- 
Git-155)

