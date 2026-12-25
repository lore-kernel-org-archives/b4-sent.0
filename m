From: Xiubo Li <xiubo.li@clyso.com>
Date: Fri, 25 Dec 2026 12:55:33 +0100
Subject: [PATCH 07/11] fscache: report that a write to the cache failed for
 lack of memory
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-cachefiles-state-v1-7-583240f65562@clyso.com>
References: <20261225-cachefiles-state-v1-0-583240f65562@clyso.com>
In-Reply-To: <20261225-cachefiles-state-v1-0-583240f65562@clyso.com>
To: David Howells <dhowells@redhat.com>, Paulo Alcantara <pc@manguebit.org>, 
 "Christian Brauner (Amutable)" <brauner@kernel.org>
Cc: netfs@lists.linux.dev, linux-fsdevel@vger.kernel.org, 
 ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798199734; l=1275;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=2xyATCaAS9eTme4fgw5ZlSv2fY+IBWGw8o3gmJuPtFQ=;
 b=37I7Zm4vin7PwCpX3JaqSriDl9whEnFwnsyrdry1Z7Nw27VKgufaGWV4VdL2tWjtmNEuuNWy+
 UX7eyMEVjJZAOPRJ/PwxzmZUbXEPt7qGlQfIHuqg35A1VnaKPTm6XUL
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If the allocation in __fscache_write_to_cache() fails, the caller is told
-ENOBUFS.  That means that the cache doesn't store the data, and ceph, the
only user, ignores it.  But the cache may have older data for that range,
which is returned when the file is read again.

Return -ENOMEM.  ceph then invalidates the cookie, as for other errors.

With the allocation made to fail while overwriting cached files, 8 of 8 had
the old data when read again before, and 0 of 8 with this patch.

Fixes: b6e16652d6c0 ("fscache: Implement higher-level write I/O interface")
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/netfs/fscache_io.c | 5 ++++-
 1 file changed, 4 insertions(+), 1 deletion(-)

diff --git a/fs/netfs/fscache_io.c b/fs/netfs/fscache_io.c
index ea0b11807034..aa06f26bcc7a 100644
--- a/fs/netfs/fscache_io.c
+++ b/fs/netfs/fscache_io.c
@@ -224,8 +224,11 @@ void __fscache_write_to_cache(struct fscache_cookie *cookie,
 	_enter("%llx,%zx", start, len);
 
 	wreq = kzalloc_obj(struct fscache_write_request, GFP_NOFS);
-	if (!wreq)
+	if (!wreq) {
+		/* Not -ENOBUFS: the cache may have older data there. */
+		ret = -ENOMEM;
 		goto abandon;
+	}
 	wreq->mapping		= mapping;
 	wreq->start		= start;
 	wreq->len		= len;

-- 
2.53.0

