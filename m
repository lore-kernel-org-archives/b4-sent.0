From: Alex Ainscow <aainscow@uk.ibm.com>
Date: Mon, 07 Dec 2026 22:59:51 +0000
Subject: [PATCH 1/8] libceph: free the encrypted tail of a message revoked
 on msgr2 secure
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-b4-libceph-revoke-fixes-v1-1-9afe8acaf610@uk.ibm.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796684581; l=1320;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=fwN134z91ap2ltY56pfH5+DqTZjZfmxuVMSw9ERDnas=;
 b=6PvSUj9HkvY+kuSR8GrOZggncbUO9vO4w/wpMpNLwQWX1xkAR3bcSP1HpjTPKR3lh9/Vq/6IG
 LbfdxQDNaSkAf7mBug6OJiwISXF4iMLG6+5uZ0ObczzdvYRpratswGJ
X-Developer-Key: i=aainscow@uk.ibm.com; a=ed25519;
 pk=VlrkYHn/ahAgYEx7wjI3JQeBO/6/uCw4k8oYcEnn6dE=
X-Endpoint-Received: by B4 Relay for aainscow@uk.ibm.com/20261119 with auth_id=1568
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In secure mode the tail of a message is read into a page vector of its
own and decrypted from there; decrypt_tail() frees the vector.  A
message revoked while its tail is read has the rest skipped instead, and
the vector stays: the next message with a tail warns that one is still
set and leaks it.

Free it when a message is revoked.

Found and fixed with the help of Claude Code, an AI coding assistant.

Fixes: 2ea88716369a ("libceph: make recv path in secure mode work the same as send path")
Cc: stable@vger.kernel.org
Signed-off-by: Alex Ainscow <aainscow@uk.ibm.com>
---
 net/ceph/messenger_v2.c | 8 ++++++++
 1 file changed, 8 insertions(+)

diff --git a/net/ceph/messenger_v2.c b/net/ceph/messenger_v2.c
index 9a725541f89b..bbfd89dfee34 100644
--- a/net/ceph/messenger_v2.c
+++ b/net/ceph/messenger_v2.c
@@ -3965,6 +3965,14 @@ void ceph_con_v2_revoke_incoming(struct ceph_connection *con)
 		WARN(1, "bad in_state %d", con->v2.in_state);
 		break;
 	}
+
+	/* the rest of an encrypted tail is skipped, not decrypted */
+	if (con->v2.in_enc_pages) {
+		ceph_release_page_vector(con->v2.in_enc_pages,
+					 con->v2.in_enc_page_cnt);
+		con->v2.in_enc_pages = NULL;
+		con->v2.in_enc_page_cnt = 0;
+	}
 }
 
 bool ceph_con_v2_opened(struct ceph_connection *con)

-- 
Git-155)

