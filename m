From: James Sawyer <james@jamessawyer.co.uk>
Date: Wed, 23 Dec 2026 14:10:53 +0000
Subject: [PATCH] SUNRPC: hash auth.unix.ip entries with a keyed hash of the
 whole address
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-sunrpc-ipmap-siphash-v1-1-fe6b2c73daff@jamessawyer.co.uk>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMwQqDMAyA4VeRnBdoK+vBV5EdsprZCHahmWMgv
 vu6efwO/7+DcRU2GLodKr/F5Fka/KWDlKnMjDI1Q3Ah+hB6tK1UTSi6kqKJZrKM5K89uzi56Al
 aqpUf8vlvx9tp2+4Lp9fvBcfxBVNVZRR4AAAA
X-Change-ID: 20261223-sunrpc-ipmap-siphash-a153e06d061a
To: Trond Myklebust <trondmy@kernel.org>, Anna Schumaker <anna@kernel.org>, 
 Chuck Lever <cel@kernel.org>, Jeff Layton <jlayton@kernel.org>, 
 NeilBrown <neil@brown.name>, Olga Kornievskaia <okorniev@redhat.com>, 
 Dai Ngo <Dai.Ngo@oracle.com>, Tom Talpey <tom@talpey.com>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Simon Horman <horms@kernel.org>
Cc: linux-nfs@vger.kernel.org, netdev@vger.kernel.org, 
 linux-kernel@vger.kernel.org, James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798035053; l=2722;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=ri/sohsY2Qszsvnpq7F8FCizvoR6A8YV0a7cZXPG8wA=;
 b=vTQhLLCGzji+C0xx3wOoAUiy3jIHUCqWzk3NrGfL4w0f40nxjk886dFVUWCGspufp4zsmDahz
 qnN3AV65S9DDgS1KokAAxh9AdC2to8QNy7pzvjnb8VcAhVZhYagYYpk
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

hash_ip6() is hash_32(ipv6_addr_hash(ip), IP_HASHBITS). ipv6_addr_hash()
XOR-folds the four words of the address and hash_32() has no key, so a
client that owns a /64 can pick source addresses with the same fold and
put every one of them in the same one of the 256 buckets.

Entries are created for any client address that sends an RPC with a
non-zero procedure, before export permission is known: rpc.mountd
answers "no domain" and the negative entry stays for its ttl, 30
minutes by default. Every lookup of a new address walks the bucket,
and insertion walks it again under the cache-wide hash_lock.

On a 2 vCPU VM running Ubuntu's 7.0 kernel with nfs-kernel-server, after
20,000 NFSv3 GETATTR calls from different addresses of one /64, a lookup
for a new address took on average 14 us when the addresses were random
and 689 us when they shared a fold.

Hash the whole address with siphash and a random key.

Fixes: 1da177e4c3f4 ("Linux-2.6.12-rc2")
Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
Found by reading the source with LLM assistance. The timings above are
from a stock Ubuntu 7.0 kernel; the patched kernel was built from
v7.4-rc1 and booted in a VM serving NFSv3, but I have no in-kernel
timing comparison between patched and unpatched kernels.
---
 net/sunrpc/svcauth_unix.c | 12 +++++++++++-
 1 file changed, 11 insertions(+), 1 deletion(-)

diff --git a/net/sunrpc/svcauth_unix.c b/net/sunrpc/svcauth_unix.c
index a68fe44d1f62..2bd206c3165b 100644
--- a/net/sunrpc/svcauth_unix.c
+++ b/net/sunrpc/svcauth_unix.c
@@ -11,6 +11,8 @@
 #include <linux/err.h>
 #include <linux/seq_file.h>
 #include <linux/hash.h>
+#include <linux/net.h>
+#include <linux/siphash.h>
 #include <linux/string.h>
 #include <linux/slab.h>
 #include <net/sock.h>
@@ -117,9 +119,17 @@ static void ip_map_put(struct kref *kref)
 	kfree_rcu(im, m_rcu);
 }
 
+static siphash_key_t ip_map_hash_key __read_mostly;
+
+/*
+ * The address comes from whoever connects, so hash all of it with a secret
+ * key: ipv6_addr_hash() XOR-folds the address and hash_32() has no key, which
+ * let a client that owns a /64 put all of its addresses in one bucket.
+ */
 static inline int hash_ip6(const struct in6_addr *ip)
 {
-	return hash_32(ipv6_addr_hash(ip), IP_HASHBITS);
+	net_get_random_once(&ip_map_hash_key, sizeof(ip_map_hash_key));
+	return siphash(ip, sizeof(*ip), &ip_map_hash_key) & (IP_HASHMAX - 1);
 }
 static int ip_map_match(struct cache_head *corig, struct cache_head *cnew)
 {

---
base-commit: 6628e7d4c6b25c8d18f1345e3a20d21829aae7e4
change-id: 20261223-sunrpc-ipmap-siphash-a153e06d061a

Best regards,
--  
James Sawyer <james@jamessawyer.co.uk>

