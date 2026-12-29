From: Shahak Morag <smorag@akamai.com>
Date: Tue, 29 Dec 2026 14:48:05 +0200
Subject: [PATCH] NFS: free the losing client of nfs_get_client() via
 nfs_put_client()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-p-09-v1-1-5a795cf685a2@akamai.com>
X-B4-Tracking: v=1; b=H4sIAASsM2sC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIyML3QJdA0tdM8s0C6MUc3MLA+NUJaDSgqLUtMwKsDHRsRB+cWlSVmp
 yCUivUm0tAEy+/JZoAAAA
X-Change-ID: 20261228-p-09-69f82d77803e
To: Trond Myklebust <trondmy@kernel.org>, Anna Schumaker <anna@kernel.org>, 
 Benjamin Coddington <bcodding@hammerspace.com>, 
 Andy Adamson <andros@netapp.com>
Cc: Trond Myklebust <Trond.Myklebust@netapp.com>, linux-nfs@vger.kernel.org, 
 Arad Cohen <arcohen@akamai.com>, stable@vger.kernel.org, 
 Shahak Morag <smorag@akamai.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798548484; l=3006;
 i=smorag@akamai.com; s=20261228; h=from:subject:message-id;
 bh=U2Y6hYFqqbjACdz1wiJX3uJPKt+zjhgm6EFiZR+/1Xo=;
 b=28mvjEjDrWLqukJADvS6aGKL9AhJrWQekNURCEBk2qjn8Xlhnb/9eMdbus/pCtliXcEnu5PEU
 kI7jB+MlNUZDNqbtybaNOkxaC6VE/184yx7wKq9OIdX+CwTUBusDJ+1
X-Developer-Key: i=smorag@akamai.com; a=ed25519;
 pk=q1prGq9QL1BKPmff6tqQEAiGPqJMbq6axbIXMryVotQ=
X-Endpoint-Received: by B4 Relay for smorag@akamai.com/20261228 with auth_id=2027
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When two mounts of the same server race in nfs_get_client(), the one
that finds the other's client in nfs_match_client() frees the client
it allocated with ->free_client(). For NFSv4.0, nfs4_alloc_client()
has already registered that client in cb_ident_idr, and only
nfs_put_client() removes it from there, so the IDR keeps a pointer to
the freed client. A later CB_COMPOUND carrying that callback ident
makes nfs4_find_client_ident() take a reference on freed memory.
->free_client() also ignores any reference that such a lookup took
while the new client was still registered.

Commit d05c2007b3d8 ("NFSv4: remove callback IDR entry on client
allocation failure") fixed the nfs4_alloc_client() error path, but not
this one.

Release the losing client with nfs_put_client(), which removes the
callback ident under nfs_client_lock and frees the client only when
the last reference is dropped. The client was never added to
nfs_client_list, so initialise cl_share_link in nfs_alloc_client() to
make the list_del() in nfs_put_client() safe.

Found with an AI-assisted code review (Claude Code). Tested on a KASAN
kernel in QEMU with a reproducer (fake NFSv4.0 server, two racing
mounts, then a CB_COMPOUND for the loser's callback ident): before
this patch KASAN reported a slab-use-after-free in
nfs4_find_client_ident(); with it that CB_COMPOUND gets the same error
reply as an unknown ident, with no KASAN report in 6 runs (3 with the
loser racing, 3 with it killed while waiting in nfs_match_client()).

Fixes: f4eecd5da342 ("NFS implement v4.0 callback_ident")
Cc: stable@vger.kernel.org
Co-developed-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Shahak Morag <smorag@akamai.com>
---
Retested on linux-next 20261221 (x86_64, KASAN, QEMU/KVM): the bug
reproduces without this patch and does not with it.
A reproducer is available to the maintainers on request.
---
 fs/nfs/client.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/fs/nfs/client.c b/fs/nfs/client.c
index 400539cdb0ec..a724b8e2aa23 100644
--- a/fs/nfs/client.c
+++ b/fs/nfs/client.c
@@ -161,6 +161,7 @@ struct nfs_client *nfs_alloc_client(const struct nfs_client_initdata *cl_init)
 	clp->rpc_ops = clp->cl_nfs_mod->rpc_ops;
 
 	refcount_set(&clp->cl_count, 1);
+	INIT_LIST_HEAD(&clp->cl_share_link);
 	clp->cl_cons_state = NFS_CS_INITING;
 
 	memcpy(&clp->cl_addr, cl_init->addr, cl_init->addrlen);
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
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261228-p-09-69f82d77803e

Best regards,
--  
Shahak Morag <smorag@akamai.com>

