From: Alex Ainscow <aainscow@uk.ibm.com>
Date: Wed, 09 Dec 2026 13:41:01 +0000
Subject: [PATCH 18/25] ceph: read from the primary when the object version
 is needed
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-libceph-ec-direct-reads-pool-migration-v1-18-855629aab191@uk.ibm.com>
References: <20261209-libceph-ec-direct-reads-pool-migration-v1-0-855629aab191@uk.ibm.com>
In-Reply-To: <20261209-libceph-ec-direct-reads-pool-migration-v1-0-855629aab191@uk.ibm.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Xiubo Li <xiubo.li@clyso.com>, Viacheslav Dubeyko <slava@dubeyko.com>
Cc: Jeff Layton <jlayton@kernel.org>, Kees Cook <kees@kernel.org>, 
 "Gustavo A. R. Silva" <gustavoars@kernel.org>, ceph-devel@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-hardening@vger.kernel.org, 
 Alex Ainscow <aainscow@uk.ibm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796823656; l=1842;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=4IXHFixBuby4aSUkRmd+jkd/5ioD/TEp0jPv6NGVaHU=;
 b=8r7kpD57DrY8S1ahc8Lzqxx0Aw2p1fc/7IvQutP1+CUw3yz2VL0PJIz/DfyaH+ZM+R9JEJkUg
 uvK9ihTjqtKDQCa1XJIwzJgnJN100ecMUbUVetmXLQZEqYjrKYSClBp
X-Developer-Key: i=aainscow@uk.ibm.com; a=ed25519;
 pk=VlrkYHn/ahAgYEx7wjI3JQeBO/6/uCw4k8oYcEnn6dE=
X-Endpoint-Received: by B4 Relay for aainscow@uk.ibm.com/20261119 with auth_id=1568
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The fscrypt read-modify-write in ceph_sync_write() and the fscrypt
truncate (through __ceph_sync_read() with last_objver) take the object
version from the reply to a read and assert it on the write that
follows.  With EC direct reads, added later in this series, such a
read can be served by a shard other than the primary or split across
several shards, and the version in the reply is then not the object's.

Clear the replica read flags on these reads, so that they always go to
the primary.  That takes them off the replicas of a replicated pool as
well, where the version would have been right: they are two reads in a
truncate or a partial-block write of an encrypted file.

Written with the help of Claude Code, an AI coding assistant.

Signed-off-by: Alex Ainscow <aainscow@uk.ibm.com>
---
 fs/ceph/file.c | 9 +++++++++
 1 file changed, 9 insertions(+)

diff --git a/fs/ceph/file.c b/fs/ceph/file.c
index 6d56a9b2447e..79dfe500b2be 100644
--- a/fs/ceph/file.c
+++ b/fs/ceph/file.c
@@ -1137,6 +1137,11 @@ ssize_t __ceph_sync_read(struct inode *inode, loff_t *ki_pos,
 			break;
 		}
 
+		/* only the primary can be trusted with the object version */
+		if (last_objver)
+			req->r_flags &= ~(CEPH_OSD_FLAG_BALANCE_READS |
+					  CEPH_OSD_FLAG_LOCALIZE_READS);
+
 		/* adjust len downward if the request truncated the len */
 		if (off + len > read_off + read_len)
 			len = read_off + read_len - off;
@@ -1879,6 +1884,10 @@ ceph_sync_write(struct kiocb *iocb, struct iov_iter *from, loff_t pos,
 				break;
 			}
 
+			/* assert_ver must come from the primary */
+			req->r_flags &= ~(CEPH_OSD_FLAG_BALANCE_READS |
+					  CEPH_OSD_FLAG_LOCALIZE_READS);
+
 			/* Something is misaligned! */
 			if (read_len != CEPH_FSCRYPT_BLOCK_SIZE) {
 				ceph_osdc_put_request(req);

-- 
Git-155)

