From: Xiubo Li <xiubo.li@clyso.com>
Date: Fri, 25 Dec 2026 12:55:36 +0100
Subject: [PATCH 10/11] fscache: report a failed write before the folios are
 released
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-cachefiles-state-v1-10-583240f65562@clyso.com>
References: <20261225-cachefiles-state-v1-0-583240f65562@clyso.com>
In-Reply-To: <20261225-cachefiles-state-v1-0-583240f65562@clyso.com>
To: David Howells <dhowells@redhat.com>, Paulo Alcantara <pc@manguebit.org>, 
 "Christian Brauner (Amutable)" <brauner@kernel.org>
Cc: netfs@lists.linux.dev, linux-fsdevel@vger.kernel.org, 
 ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798199734; l=1979;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=De0PGAuzvBhfvlCDm1dcS8CAevmSW6nReZRoxoYrIcI=;
 b=1hxPH3rrC4fvPx+Fd83qFQdyaIc4YDnDVSuJ2yEj6GhAI3tM7i+S3wuEzUirUlRwuLcKj1Pxn
 Zpxx+APcZkvBoPyzYGrYhizgkTaDHevuxvLx7sOc8lFTbkP3yDOxO6Z
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When a write to the cache fails, fscache_wreq_done() ends PG_private_2 on
the folios and then calls the function of the network filesystem, which
invalidates the cache object.  In between, the folios can be dropped and
read again.  That read finds what the cache had before the write.

Call the function first.

With writes to the cache made to fail and a
delay of 400 ms between the two steps, on a KASAN and lockdep kernel, 15 of
16 files had the old data when read again before, and 0 of 16 with this
patch.

Fixes: b6e16652d6c0 ("fscache: Implement higher-level write I/O interface")
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/netfs/fscache_io.c | 13 ++++++++-----
 1 file changed, 8 insertions(+), 5 deletions(-)

diff --git a/fs/netfs/fscache_io.c b/fs/netfs/fscache_io.c
index aa06f26bcc7a..8f5787b61786 100644
--- a/fs/netfs/fscache_io.c
+++ b/fs/netfs/fscache_io.c
@@ -196,12 +196,15 @@ static void fscache_wreq_done(void *priv, ssize_t transferred_or_error)
 {
 	struct fscache_write_request *wreq = priv;
 
+	/* If this failed, the cache may have older data there.  Let the netfs
+	 * invalidate it before the folios can be dropped and read again.
+	 */
+	if (wreq->term_func)
+		wreq->term_func(wreq->term_func_priv, transferred_or_error);
+
 	if (wreq->using_pgpriv2)
 		fscache_clear_page_bits(wreq->mapping, wreq->start, wreq->len,
 					wreq->set_bits);
-
-	if (wreq->term_func)
-		wreq->term_func(wreq->term_func_priv, transferred_or_error);
 	fscache_end_operation(&wreq->cache_resources);
 	kfree(wreq);
 }
@@ -260,10 +263,10 @@ void __fscache_write_to_cache(struct fscache_cookie *cookie,
 abandon_free:
 	kfree(wreq);
 abandon:
-	if (using_pgpriv2)
-		fscache_clear_page_bits(mapping, start, len, cond);
 	if (term_func)
 		term_func(term_func_priv, ret);
+	if (using_pgpriv2)
+		fscache_clear_page_bits(mapping, start, len, cond);
 }
 EXPORT_SYMBOL(__fscache_write_to_cache);
 

-- 
2.53.0

