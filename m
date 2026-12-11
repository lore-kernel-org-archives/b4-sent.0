From: Xiubo Li <xiubo.li@clyso.com>
Date: Fri, 11 Dec 2026 07:49:53 +0100
Subject: [PATCH v4 6/6] ceph: write the dirty folios back when Fc is
 revoked
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-ceph-append-excl-v4-6-33158ce731d2@clyso.com>
References: <20261211-ceph-append-excl-v4-0-33158ce731d2@clyso.com>
In-Reply-To: <20261211-ceph-append-excl-v4-0-33158ce731d2@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Anthony D'Atri <anthony.datri@gmail.com>, Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796971794; l=2511;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=RTR4Hnq4ibQwkOBGT2+Gzqbz/SKJeGZ9vxJrnVwzMi0=;
 b=yy5yW/ZgWsVKBu2xbJTg1AsBPKb+hUbefgGbaxQOpSmIdOZWrRu3Y7vRrF/18afER/2g7DS9g
 GOpdvw/sk9BCubYPHHpBOg+24YoKPD5zpu2CCBv70a5gV73zhm+v3xK
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the MDS revokes Fc, ceph_check_caps() does not invalidate the page
cache while the inode has dirty folios, and Fc stays in use for as long
as the page cache is not empty.  A revoke of Fb queues the writeback of
those folios, but they may be there without one: a store through a
shared mapping while the filelock is in MIX dirties a folio under Fw,
without Fb.  Nothing writes such a folio back then, and the revoke of
Fc is only acked after the flusher threads got to it, up to
dirty_expire_centisecs (30 s) later.

Seen with the O_APPEND turns of the previous patches and a mapped write
on one of the clients: the filelock stayed in SYNC->MIX, the MDS
waiting for the Fc of the client with the mapping, and every writer of
the file waited for Fw.  Most runs of the test below stalled like that
once or twice.

Queue the writeback when Fc is being revoked and there are dirty
folios, as for Fb and LAZYIO.

  two clients appending 64-byte records, 1500 each, while a third
  process on the first client stores a byte through a MAP_SHARED
  mapping of the file:

  | version                                | runs | longest write()   |
  |----------------------------------------|------|-------------------|
  | without this patch                     | 3    | 30.6, 29.8, 0.2 s |
  | same, with dirty_expire_centisecs=500  | 3    | 4.8, 5.3, 0.2 s   |
  | with it                                | 16   | 0.17-0.60 s       |

No record was lost in any of these runs.

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/caps.c | 6 ++++++
 1 file changed, 6 insertions(+)

diff --git a/fs/ceph/caps.c b/fs/ceph/caps.c
index 708aea5318bc..c4a8cbd08fc9 100644
--- a/fs/ceph/caps.c
+++ b/fs/ceph/caps.c
@@ -2526,10 +2526,16 @@ void ceph_check_caps(struct ceph_inode_info *ci, int flags)
 			 * LAZYIO is revoked while it was covering for BUFFER
 			 * (dirty pages exist, but BUFFER isn't issued), and to
 			 * Fw kept for them (__ceph_append_dirty_caps()).
+			 *
+			 * So does the revoke of CACHE: the page cache is not
+			 * invalidated while there are dirty pages (see above),
+			 * e.g. those of a mapped write without BUFFER, and
+			 * CACHE stays in use until they are written back.
 			 */
 			if (S_ISREG(inode->i_mode) && ci->i_wrbuffer_ref &&
 			    (revoking & (CEPH_CAP_FILE_BUFFER |
 					 CEPH_CAP_FILE_LAZYIO |
+					 CEPH_CAP_FILE_CACHE |
 					 (cap_used & CEPH_CAP_FILE_WR))))
 				queue_writeback = true;
 		}

-- 
2.53.0

