From: James Sawyer <james@jamessawyer.co.uk>
Date: Fri, 01 Jan 2027 19:39:38 +0000
Subject: [PATCH 2/2] NFSv4: Do not merge clients with different transport
 security
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-nfs-xprtsec-merge-v1-2-fbbeaa262370@jamessawyer.co.uk>
References: <20270101-nfs-xprtsec-merge-v1-0-fbbeaa262370@jamessawyer.co.uk>
In-Reply-To: <20270101-nfs-xprtsec-merge-v1-0-fbbeaa262370@jamessawyer.co.uk>
To: Trond Myklebust <trondmy@kernel.org>, Anna Schumaker <anna@kernel.org>
Cc: Benjamin Coddington <bcodding@hammerspace.com>, 
 Chuck Lever <cel@kernel.org>, linux-nfs@vger.kernel.org, 
 stable@vger.kernel.org, James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798832388; l=4259;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=Hi338OzOWvgFhP4CtZQCthKnZ0H7P/6IY26mn5OF5PM=;
 b=aeWrPLDW+knnM0XDiEIfSkQJv2MuPWFb4hdHDLnfw91D+pUJOug9+5CKMIZnUkDASokcyeady
 ehD7+58Oa7XCupSyGt1B39mf+NpTEYRrZGOylyEjmNPG2Z1WYUXDalf
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

nfs_match_client() compares the xprtsec policy and the certificates, but
trunking discovery runs later and does not. Two xprtsec=mtls mounts of one
server with different cert_serial= values end up on one nfs_client, and
the second mount silently uses the certificate of the first.

Move the comparison to a helper and use it in the trunking walk as well.
On a mismatch fail the mount with -EPERM. Keep the client ID in that case,
because the older nfs_client is using it.

Two such mounts of one server now fail instead of sharing an identity.
Making them work together would need an owner string for each certificate.

Fixes: fb2cba0854a7 ("NFS: Check the TLS certificate fields in nfs_match_client()")
Cc: stable@vger.kernel.org
Assisted-by: Claude:claude-opus-5-6
Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
 fs/nfs/client.c      | 10 +---------
 fs/nfs/internal.h    | 11 +++++++++++
 fs/nfs/nfs40client.c |  8 ++++++++
 fs/nfs/nfs4client.c  | 11 +++++++++++
 fs/nfs/nfs4state.c   |  1 +
 5 files changed, 32 insertions(+), 9 deletions(-)

diff --git a/fs/nfs/client.c b/fs/nfs/client.c
index 400539cdb0ecb..33315339a238f 100644
--- a/fs/nfs/client.c
+++ b/fs/nfs/client.c
@@ -355,16 +355,8 @@ static struct nfs_client *nfs_match_client(const struct nfs_client_initdata *dat
 				continue;
 
 		/* Match the xprt security policy */
-		if (clp->cl_xprtsec.policy != data->xprtsec.policy)
+		if (!nfs_match_xprtsec(&clp->cl_xprtsec, &data->xprtsec))
 			continue;
-		if (clp->cl_xprtsec.policy == RPC_XPRTSEC_TLS_X509) {
-			if (clp->cl_xprtsec.cert_serial !=
-			    data->xprtsec.cert_serial)
-				continue;
-			if (clp->cl_xprtsec.privkey_serial !=
-			    data->xprtsec.privkey_serial)
-				continue;
-		}
 
 		refcount_inc(&clp->cl_count);
 		return clp;
diff --git a/fs/nfs/internal.h b/fs/nfs/internal.h
index b1f7ed6730732..e9351d02f6c79 100644
--- a/fs/nfs/internal.h
+++ b/fs/nfs/internal.h
@@ -92,6 +92,17 @@ struct nfs_client_initdata {
 	rpc_authflavor_t authflavor;		/* Auth flavor to use for DS connection */
 };
 
+static inline bool nfs_match_xprtsec(const struct xprtsec_parms *a,
+				     const struct xprtsec_parms *b)
+{
+	if (a->policy != b->policy)
+		return false;
+	if (a->policy != RPC_XPRTSEC_TLS_X509)
+		return true;
+	return a->cert_serial == b->cert_serial &&
+	       a->privkey_serial == b->privkey_serial;
+}
+
 /*
  * In-kernel mount arguments
  */
diff --git a/fs/nfs/nfs40client.c b/fs/nfs/nfs40client.c
index f44d68faea937..0a249642242e6 100644
--- a/fs/nfs/nfs40client.c
+++ b/fs/nfs/nfs40client.c
@@ -149,6 +149,14 @@ static int nfs40_walk_client_list(struct nfs_client *new,
 		if ((new != pos) && nfs4_same_verifier(&pos->cl_confirm,
 						       &new->cl_confirm))
 			continue;
+		/*
+		 * "pos" does not have the transport security that "new"
+		 * asked for. Fail the mount instead of using it.
+		 */
+		if (!nfs_match_xprtsec(&pos->cl_xprtsec, &new->cl_xprtsec)) {
+			status = -EPERM;
+			goto out_unlock;
+		}
 		/*
 		 * But if the cl_confirm's are different, then the only
 		 * way that a SETCLIENTID_CONFIRM to pos can succeed is
diff --git a/fs/nfs/nfs4client.c b/fs/nfs/nfs4client.c
index 440f8496b7176..0cfbe0c2783b3 100644
--- a/fs/nfs/nfs4client.c
+++ b/fs/nfs/nfs4client.c
@@ -623,6 +623,17 @@ int nfs41_walk_client_list(struct nfs_client *new,
 						     new->cl_serverowner))
 			continue;
 
+		/*
+		 * The server takes both for the same client, but "pos" does
+		 * not have the transport security that "new" asked for. Fail
+		 * the mount, and leave the client ID alone: "pos" is using it.
+		 */
+		if (!nfs_match_xprtsec(&pos->cl_xprtsec, &new->cl_xprtsec)) {
+			new->cl_preserve_clid = true;
+			status = -EPERM;
+			goto out;
+		}
+
 found:
 		refcount_inc(&pos->cl_count);
 		*result = pos;
diff --git a/fs/nfs/nfs4state.c b/fs/nfs/nfs4state.c
index 8cd178f1da4c0..a3ea9fbee33ee 100644
--- a/fs/nfs/nfs4state.c
+++ b/fs/nfs/nfs4state.c
@@ -2299,6 +2299,7 @@ int nfs4_discover_server_trunking(struct nfs_client *clp,
 	case 0:
 	case -EINTR:
 	case -ERESTARTSYS:
+	case -EPERM:
 		break;
 	case -ETIMEDOUT:
 		if (clnt->cl_softrtry)

-- 
2.98.0

