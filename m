From: Henrique Carvalho <haraujo-de-carvalho@tuxcare.com>
Date: Wed, 30 Dec 2026 13:55:32 +0100
Subject: [PATCH] NFS: drop redundant wait in nfs_found_client()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-b4-nfs-cleanp-v1-1-440f45661910@tuxcare.com>
X-B4-Tracking: v=1; b=H4sIAEP/NGsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDI2MD3SQT3by0Yt3knNTEvAJdUyPDREsTgyRDIxNzJaCegqLUtMwKsHn
 RsbW1AD8hC9FfAAAA
X-Change-ID: 20261230-b4-nfs-cleanp-521a940b1247
To: Trond Myklebust <trondmy@kernel.org>, Anna Schumaker <anna@kernel.org>, 
 Benjamin Coddington <bcodding@hammerspace.com>
Cc: linux-nfs@vger.kernel.org, 
 Henrique Carvalho <haraujo-de-carvalho@tuxcare.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798635335; l=1805;
 i=haraujo-de-carvalho@tuxcare.com; s=20261230; h=from:subject:message-id;
 bh=de0RY9jfAdVfU5/+Meo7McxN3JHcD8eIzYDN2Vt4Ssw=;
 b=v/dW558khREB71MP6GveXOCX4nEAflLWBVEGG2YlGkqey+OfB/ueQNJNo2lrXoH2QvpM6FQJn
 nseJ4tmxBMPDz2fx412vuOvwKF4kImzaq1lf0IooPkzA9ntWFkMwQgA
X-Developer-Key: i=haraujo-de-carvalho@tuxcare.com; a=ed25519;
 pk=SCoN19f3P5jbeXhD7SbYFh0LcvsOFO6WM+xJsy/6O5Q=
X-Endpoint-Received: by B4 Relay for haraujo-de-carvalho@tuxcare.com/20261230 with auth_id=2054
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

nfs_found_client() waits for the client to finish initialising. This was
needed when nfs_match_client() could return a client that was still
being set up, but since commit c156618e1510 ("nfs: fix a deadlock in nfs
client initialization"), nfs_match_client() does that wait itself and
only returns clients that have finished initialising.

Remove the wait and get the result with nfs_client_init_status().

Assisted-by: Claude:claude-opus-5-6
Signed-off-by: Henrique Carvalho <haraujo-de-carvalho@tuxcare.com>
---
 fs/nfs/client.c | 11 +++--------
 1 file changed, 3 insertions(+), 8 deletions(-)

diff --git a/fs/nfs/client.c b/fs/nfs/client.c
index 400539cdb0ec..d21b7712eed4 100644
--- a/fs/nfs/client.c
+++ b/fs/nfs/client.c
@@ -408,7 +408,8 @@ int nfs_wait_client_init_complete(const struct nfs_client *clp)
 EXPORT_SYMBOL_GPL(nfs_wait_client_init_complete);
 
 /*
- * Found an existing client.  Make sure it's ready before returning.
+ * Found an existing client.  nfs_match_client() has already waited for it to
+ * finish initialising, but it may have been marked as failed since.
  */
 static struct nfs_client *
 nfs_found_client(const struct nfs_client_initdata *cl_init,
@@ -416,14 +417,8 @@ nfs_found_client(const struct nfs_client_initdata *cl_init,
 {
 	int error;
 
-	error = nfs_wait_client_init_complete(clp);
+	error = nfs_client_init_status(clp);
 	if (error < 0) {
-		nfs_put_client(clp);
-		return ERR_PTR(-ERESTARTSYS);
-	}
-
-	if (clp->cl_cons_state < NFS_CS_READY) {
-		error = clp->cl_cons_state;
 		nfs_put_client(clp);
 		return ERR_PTR(error);
 	}

---
base-commit: 19ccdec18fd37b0d8444f1eccf231f2e344450a2
change-id: 20261230-b4-nfs-cleanp-521a940b1247

Best regards,
-- 
Henrique Carvalho <haraujo-de-carvalho@tuxcare.com>

