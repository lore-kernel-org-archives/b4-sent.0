From: Xiubo Li <xiubo.li@clyso.com>
Date: Fri, 25 Dec 2026 12:55:37 +0100
Subject: [PATCH 11/11] cachefiles: don't trace a write request that was
 freed
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-cachefiles-state-v1-11-583240f65562@clyso.com>
References: <20261225-cachefiles-state-v1-0-583240f65562@clyso.com>
In-Reply-To: <20261225-cachefiles-state-v1-0-583240f65562@clyso.com>
To: David Howells <dhowells@redhat.com>, Paulo Alcantara <pc@manguebit.org>, 
 "Christian Brauner (Amutable)" <brauner@kernel.org>
Cc: netfs@lists.linux.dev, linux-fsdevel@vger.kernel.org, 
 ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798199734; l=2587;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=6IjwuruVkwYyZ4J7WaK3Bri1m4Zfs4NIkZQmfNRz35g=;
 b=eFe1OIm49cEDaxlodIzFqj3XEH/l+QkKirJoBEzitqS1t7fzUOggbLSpwfMQrylVQev8KE5qA
 s9SF/CtnXdqCDOMj5TBPMBPju1ljB+U7DyIlgK/hvmJvtV+uDfEJg1n
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If the cache is no longer usable, cachefiles_write() calls ->term_func()
and then passes term_func_priv to trace_netfs_sreq().  That is wrong in
two ways: the termination function may have freed what term_func_priv
points to, and that isn't a netfs_io_subrequest if the write was started
by fscache_write_to_cache(), but a struct fscache_write_request.

With the netfs_sreq tracepoint enabled, a CephFS mount with "-o fsc" and
the cache being withdrawn, KASAN reports:

  BUG: KASAN: slab-use-after-free in trace_event_raw_event_netfs_sreq
  Call Trace:
   cachefiles_write
   __fscache_write_to_cache
   ceph_submit_write
   ceph_writepages_start
  Freed by task 9717:
   kfree
   cachefiles_write
   __fscache_write_to_cache

followed by a general protection fault in the same function.

To hit this reliably, a delay of 20 ms was added before the write, and
cachefilesd was restarted about every second while 14 processes were
writing.  That crashed within 30 seconds without this patch, and it ran
through with it (58736 writes, no reports).

Only cachefiles_issue_write() has a subrequest, so check the state of the
cache and trace the failure there, before the subrequest is terminated.

Fixes: bcb33f79e15d ("cachefiles: Add some subrequest tracepoints")
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/cachefiles/io.c | 13 +++++++++----
 1 file changed, 9 insertions(+), 4 deletions(-)

diff --git a/fs/cachefiles/io.c b/fs/cachefiles/io.c
index f96e5e6e04e2..0474e274485b 100644
--- a/fs/cachefiles/io.c
+++ b/fs/cachefiles/io.c
@@ -388,7 +388,6 @@ static int cachefiles_write(struct netfs_cache_resources *cres,
 	if (!fscache_wait_for_operation(cres, FSCACHE_WANT_WRITE)) {
 		if (term_func)
 			term_func(term_func_priv, -ENOBUFS);
-		trace_netfs_sreq(term_func_priv, netfs_sreq_trace_cache_nowrite);
 		return -ENOBUFS;
 	}
 
@@ -634,10 +633,16 @@ static void cachefiles_issue_write(struct netfs_io_subrequest *subreq)
 		return;
 	}
 
+	if (!fscache_wait_for_operation(cres, FSCACHE_WANT_WRITE)) {
+		trace_netfs_sreq(subreq, netfs_sreq_trace_cache_nowrite);
+		netfs_write_subrequest_terminated(subreq, -ENOBUFS);
+		return;
+	}
+
 	trace_netfs_sreq(subreq, netfs_sreq_trace_cache_write);
-	cachefiles_write(&subreq->rreq->cache_resources,
-			 subreq->start, &subreq->io_iter,
-			 netfs_write_subrequest_terminated, subreq);
+	__cachefiles_write(object, cachefiles_cres_file(cres),
+			   subreq->start, &subreq->io_iter,
+			   netfs_write_subrequest_terminated, subreq);
 }
 
 /*

-- 
2.53.0

