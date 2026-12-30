From: Henrique Carvalho <haraujo-de-carvalho@tuxcare.com>
Date: Wed, 30 Dec 2026 13:57:40 +0100
Subject: [PATCH] NFSv4: remove callback ident when nfs_get_client() loses a
 race
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-b4-nfs-cb-ident-v1-1-8da39dae768e@tuxcare.com>
X-B4-Tracking: v=1; b=H4sIAMT/NGsC/x2MywqAIBAAf0X23EKuPbBfiQ5Wa+3FQiOC8N+Tj
 sMw80LiKJxgUC9EviXJEQroSsGyu7AxyloYqKZOk6lxbjD4hMtcBIcLXU+erHbGcgulOiN7ef7
 jOOX8ASeWn9phAAAA
X-Change-ID: 20261230-b4-nfs-cb-ident-a72f291a39e5
To: Trond Myklebust <trondmy@kernel.org>, Anna Schumaker <anna@kernel.org>
Cc: Benjamin Coddington <bcodding@hammerspace.com>, 
 linux-nfs@vger.kernel.org, stable@vger.kernel.org, 
 Henrique Carvalho <haraujo-de-carvalho@tuxcare.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798635465; l=2485;
 i=haraujo-de-carvalho@tuxcare.com; s=20261230; h=from:subject:message-id;
 bh=FOsIeARUp+N22KgzKZCW4kb7oC/ULm49lVD36e8yBxQ=;
 b=/GtxuNV/qSLAJZwuxzKFHA3GB38hEHzylhsJpEzFIV4HujMtocAIJdSRelX723zXPJXvjeB1m
 eP7iym7FC0fDxuVEsiipDWrCMJ6YfR0qdToxLU/DgF1YVuKPDwxEcSy
X-Developer-Key: i=haraujo-de-carvalho@tuxcare.com; a=ed25519;
 pk=SCoN19f3P5jbeXhD7SbYFh0LcvsOFO6WM+xJsy/6O5Q=
X-Endpoint-Received: by B4 Relay for haraujo-de-carvalho@tuxcare.com/20261230 with auth_id=2054
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

nfs_get_client() drops nfs_client_lock while it allocates a new client.
If another mount of the same server adds its client in the meantime, the
new one is not needed and is freed with ->free_client(). The same is done
if nfs_match_client() returns an error at that point.

For NFSv4.0, nfs4_alloc_client() has already stored the new client in
cb_ident_idr. This path never removes the entry, so the idr keeps a
pointer to freed memory. A later callback with that ident makes
nfs4_find_client_ident() take a reference on it:

  BUG: KASAN: slab-use-after-free in nfs4_find_client_ident+0x7f/0xe0
  Write of size 4 at addr ffff888005598000 by task NFSv4 callback/84
  Call Trace:
   nfs4_find_client_ident+0x7f/0xe0
   nfs4_callback_compound+0x2f0/0x1430
   nfs_callback_dispatch+0x85/0xf0
   svc_process_common+0x104b/0x1950
   svc_process+0x5ff/0xb80
   svc_recv+0x18e6/0x2530
   nfs4_callback_svc+0xbb/0x140

A similar fix, commit d05c2007b3d8 ("NFSv4: remove callback IDR entry on
client allocation failure"), fixed the error path of
nfs4_alloc_client(), but not this one.

Drop the new client with nfs_put_client() instead. The new client was
never added to nfs_client_list, so initialise cl_share_link for the
list_del() in nfs_put_client().

Fixes: f4eecd5da342 ("NFS implement v4.0 callback_ident")
Cc: stable@vger.kernel.org
Assisted-by: Claude:claude-opus-5-6
Signed-off-by: Henrique Carvalho <haraujo-de-carvalho@tuxcare.com>
---
 fs/nfs/client.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/fs/nfs/client.c b/fs/nfs/client.c
index 400539cdb0ec..fa30bbf1449b 100644
--- a/fs/nfs/client.c
+++ b/fs/nfs/client.c
@@ -173,6 +173,7 @@ struct nfs_client *nfs_alloc_client(const struct nfs_client_initdata *cl_init)
 			goto error_cleanup;
 	}
 
+	INIT_LIST_HEAD(&clp->cl_share_link);
 	INIT_LIST_HEAD(&clp->cl_superblocks);
 	clp->cl_rpcclient = ERR_PTR(-EINVAL);
 
@@ -454,8 +455,7 @@ struct nfs_client *nfs_get_client(const struct nfs_client_initdata *cl_init)
 		clp = nfs_match_client(cl_init);
 		if (clp) {
 			spin_unlock(&nn->nfs_client_lock);
-			if (new)
-				new->rpc_ops->free_client(new);
+			nfs_put_client(new);
 			if (IS_ERR(clp))
 				return clp;
 			return nfs_found_client(cl_init, clp);

---
base-commit: 19ccdec18fd37b0d8444f1eccf231f2e344450a2
change-id: 20261230-b4-nfs-cb-ident-a72f291a39e5

Best regards,
-- 
Henrique Carvalho <haraujo-de-carvalho@tuxcare.com>

