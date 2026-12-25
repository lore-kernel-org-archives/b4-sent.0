From: Xiubo Li <xiubo.li@clyso.com>
Date: Fri, 25 Dec 2026 12:55:34 +0100
Subject: [PATCH 08/11] netfs: read from the server if the cache can't be
 queried
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-cachefiles-state-v1-8-583240f65562@clyso.com>
References: <20261225-cachefiles-state-v1-0-583240f65562@clyso.com>
In-Reply-To: <20261225-cachefiles-state-v1-0-583240f65562@clyso.com>
To: David Howells <dhowells@redhat.com>, Paulo Alcantara <pc@manguebit.org>, 
 "Christian Brauner (Amutable)" <brauner@kernel.org>
Cc: netfs@lists.linux.dev, linux-fsdevel@vger.kernel.org, 
 ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798199734; l=1700;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=6CD7T4v2zNsf9kHETL8YSkVJDEyDv1+Qm+w5NXRVL1A=;
 b=am2FwjfqFVIfzBg8hyAmiUwTRQuxrUtCOShxb6PVZxCtbHM4WwAwfHpiv90sWbuH2DkkfaadH
 FvAQmP02CehDjvviENS3zK3BGjY51ES1kzNR6SHfczXOy0ZuuO5hnm6
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

netfs_read_to_pagecache() asks the cache what data it has.  If that fails,
the error is returned to the application.  For example, the lookup of the
cookie is still running when the read starts, and fails because the cache
has no space for a new file.  A read, or a write to a part of a page, then
fails with ENOBUFS, although the server could be read.

Read from the server in that case.

Found with random I/O on ceph while the cache was running out of space.
With the query made to fail, on a KASAN and lockdep kernel:

                                    before      after
  write to a part of a page
    fails with ENOBUFS              24 of 24    0 of 24
  read fails with ENOBUFS           9 of 9      0 of 13

Fixes: c990057233d1 ("cachefiles: Don't rely on backing fs storage map for most use cases")
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/netfs/buffered_read.c | 12 +++++++++---
 1 file changed, 9 insertions(+), 3 deletions(-)

diff --git a/fs/netfs/buffered_read.c b/fs/netfs/buffered_read.c
index d229e797ef23..d91785b5c5da 100644
--- a/fs/netfs/buffered_read.c
+++ b/fs/netfs/buffered_read.c
@@ -319,9 +319,15 @@ static void netfs_read_to_pagecache(struct netfs_io_request *rreq)
 				continue;
 
 			/* Get new extents */
-			ret = netfs_read_query_cache(rreq, occ);
-			if (ret < 0)
-				break;
+			if (netfs_read_query_cache(rreq, occ) < 0) {
+				/* The cache isn't usable (any more), so read
+				 * the rest from the server.
+				 */
+				for (i = 0; i < ARRAY_SIZE(occ->cached_from); i++) {
+					occ->cached_from[i] = ULLONG_MAX;
+					occ->cached_to[i]   = ULLONG_MAX;
+				}
+			}
 			continue;
 		}
 

-- 
2.53.0

