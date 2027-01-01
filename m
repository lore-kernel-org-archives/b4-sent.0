From: James Sawyer <james@jamessawyer.co.uk>
Date: Fri, 01 Jan 2027 19:39:37 +0000
Subject: [PATCH 1/2] NFSv4: Give TLS mounts their own lease
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-nfs-xprtsec-merge-v1-1-fbbeaa262370@jamessawyer.co.uk>
References: <20270101-nfs-xprtsec-merge-v1-0-fbbeaa262370@jamessawyer.co.uk>
In-Reply-To: <20270101-nfs-xprtsec-merge-v1-0-fbbeaa262370@jamessawyer.co.uk>
To: Trond Myklebust <trondmy@kernel.org>, Anna Schumaker <anna@kernel.org>
Cc: Benjamin Coddington <bcodding@hammerspace.com>, 
 Chuck Lever <cel@kernel.org>, linux-nfs@vger.kernel.org, 
 stable@vger.kernel.org, James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798832388; l=4713;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=gJlixieK8uJPdyyxrszevjHQh9c0TynuAuJfmtx6hHk=;
 b=BBQKyfHEpBk99WvMR7CaR26a6fkfCtxgsZf1Ou0SXOVodqB6lN+5G/nZzw3RayLnLwh36PRwL
 +5Tweun+NCXDqwi0MIBau7JqE9ga76ee51i0n4nyApEanWDcVOl6YjE
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A plain mount and an xprtsec=tls or xprtsec=mtls mount of the same server
send the same client owner string. The server then returns the same client
ID for both, and trunking discovery takes the two for one client. It drops
the new nfs_client with its TLS transport and uses the older, plain one.
The mount succeeds, but its traffic is not encrypted:

  mount -o vers=4.2 server:/a /mnt/a
  mount -o vers=4.2,xprtsec=tls server:/b /mnt/b

/mnt/b has no xprtsec= in /proc/mounts and file data is readable on the
wire. NFSv4.0 does the same. nfs(5) says that such a mount must fail if it
cannot have TLS.

The server need not be the same one either. If the plain mount is of a
server that forwards EXCHANGE_ID to the second one, the mount with
xprtsec=tls is served by the first server, without TLS. An automounter
with a wildcard map lets an unprivileged user cause that first mount.

Add the transport security to the owner string, so that the server gives
each kind of mount its own lease.

This does not stop one server from posing as another if both mounts have
the same transport security. That needs the client to verify the claim.

Plain mounts keep their string. A TLS client that boots into a kernel with
this change looks new to the server, so state it held before is released
when the old lease expires.

Fixes: c8407f2e560c ("NFS: Add an "xprtsec=" NFS mount option")
Cc: stable@vger.kernel.org
Assisted-by: Claude:claude-opus-5-6
Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
 fs/nfs/nfs4proc.c | 37 ++++++++++++++++++++++++++++---------
 1 file changed, 28 insertions(+), 9 deletions(-)

diff --git a/fs/nfs/nfs4proc.c b/fs/nfs/nfs4proc.c
index d09ca0a925526..58f21b1301395 100644
--- a/fs/nfs/nfs4proc.c
+++ b/fs/nfs/nfs4proc.c
@@ -6492,9 +6492,26 @@ nfs4_get_uniquifier(struct nfs_client *clp, char *buf, size_t buflen)
 	return strlen(buf);
 }
 
+/*
+ * Mounts with different transport security must not share a lease, so they
+ * have to look like different clients to the server.
+ */
+static const char *nfs4_xprtsec_client_string(const struct nfs_client *clp)
+{
+	switch (clp->cl_xprtsec.policy) {
+	case RPC_XPRTSEC_TLS_ANON:
+		return " tls";
+	case RPC_XPRTSEC_TLS_X509:
+		return " mtls";
+	default:
+		return "";
+	}
+}
+
 static int
 nfs4_init_nonuniform_client_string(struct nfs_client *clp)
 {
+	const char *sec = nfs4_xprtsec_client_string(clp);
 	char buf[NFS4_CLIENT_ID_UNIQ_LEN];
 	size_t buflen;
 	size_t len;
@@ -6508,6 +6525,7 @@ nfs4_init_nonuniform_client_string(struct nfs_client *clp)
 		strlen(clp->cl_rpcclient->cl_nodename) +
 		1 +
 		strlen(rpc_peeraddr2str(clp->cl_rpcclient, RPC_DISPLAY_ADDR)) +
+		strlen(sec) +
 		1;
 	rcu_read_unlock();
 
@@ -6529,15 +6547,15 @@ nfs4_init_nonuniform_client_string(struct nfs_client *clp)
 
 	rcu_read_lock();
 	if (buflen)
-		scnprintf(str, len, "Linux NFSv4.0 %s/%s/%s",
+		scnprintf(str, len, "Linux NFSv4.0 %s/%s/%s%s",
 			  clp->cl_rpcclient->cl_nodename, buf,
 			  rpc_peeraddr2str(clp->cl_rpcclient,
-					   RPC_DISPLAY_ADDR));
+					   RPC_DISPLAY_ADDR), sec);
 	else
-		scnprintf(str, len, "Linux NFSv4.0 %s/%s",
+		scnprintf(str, len, "Linux NFSv4.0 %s/%s%s",
 			  clp->cl_rpcclient->cl_nodename,
 			  rpc_peeraddr2str(clp->cl_rpcclient,
-					   RPC_DISPLAY_ADDR));
+					   RPC_DISPLAY_ADDR), sec);
 	rcu_read_unlock();
 
 	clp->cl_owner_id = str;
@@ -6547,6 +6565,7 @@ nfs4_init_nonuniform_client_string(struct nfs_client *clp)
 static int
 nfs4_init_uniform_client_string(struct nfs_client *clp)
 {
+	const char *sec = nfs4_xprtsec_client_string(clp);
 	char buf[NFS4_CLIENT_ID_UNIQ_LEN];
 	size_t buflen;
 	size_t len;
@@ -6556,7 +6575,7 @@ nfs4_init_uniform_client_string(struct nfs_client *clp)
 		return 0;
 
 	len = 10 + 10 + 1 + 10 + 1 +
-		strlen(clp->cl_rpcclient->cl_nodename) + 1;
+		strlen(clp->cl_rpcclient->cl_nodename) + strlen(sec) + 1;
 
 	buflen = nfs4_get_uniquifier(clp, buf, sizeof(buf));
 	if (buflen)
@@ -6575,13 +6594,13 @@ nfs4_init_uniform_client_string(struct nfs_client *clp)
 		return -ENOMEM;
 
 	if (buflen)
-		scnprintf(str, len, "Linux NFSv%u.%u %s/%s",
+		scnprintf(str, len, "Linux NFSv%u.%u %s/%s%s",
 			  clp->rpc_ops->version, clp->cl_minorversion,
-			  buf, clp->cl_rpcclient->cl_nodename);
+			  buf, clp->cl_rpcclient->cl_nodename, sec);
 	else
-		scnprintf(str, len, "Linux NFSv%u.%u %s",
+		scnprintf(str, len, "Linux NFSv%u.%u %s%s",
 			  clp->rpc_ops->version, clp->cl_minorversion,
-			  clp->cl_rpcclient->cl_nodename);
+			  clp->cl_rpcclient->cl_nodename, sec);
 	clp->cl_owner_id = str;
 	return 0;
 }

-- 
2.98.0

