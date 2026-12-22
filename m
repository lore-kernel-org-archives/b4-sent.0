From: Yu Gao <evangao.dev@foxmail.com>
Date: Tue, 22 Dec 2026 13:16:31 +0800
Subject: [PATCH ipsec 2/3] xfrm: iptfs: use memmove() for overlapping shift
 in __vec_shift()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-b4-wave1b-iptfs-v1-2-f0ccb2f9f18c@foxmail.com>
References: <20261222-b4-wave1b-iptfs-v1-0-f0ccb2f9f18c@foxmail.com>
In-Reply-To: <20261222-b4-wave1b-iptfs-v1-0-f0ccb2f9f18c@foxmail.com>
To: netdev@vger.kernel.org, ipsec@lists.linux.dev, 
 Herbert Xu <herbert@gondor.apana.org.au>, 
 Steffen Klassert <steffen.klassert@secunet.com>
Cc: "David S. Miller" <davem@davemloft.net>, 
 Eric Dumazet <edumazet@kernel.org>, Jakub Kicinski <kuba@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>, Christian Hopps <chopps@labn.net>, 
 Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797916590; l=1347;
 i=evangao.dev@foxmail.com; s=20261125; h=from:subject:message-id;
 bh=BkOp5NHr+uSAPofSYlss1pbjHbgWP55DBlYJ0zwrpig=;
 b=KHf8YIm9TrCBX7o1Br273gOI27c4kNl0chkIePugwCZprju9HEAaptoZDRxSxWhcneteCm7Z9
 odZM3ZyKvAdCyMy58m90+ISyhMgh1DRgUPWHIodMf54G5aQhLA6dtkd
X-Developer-Key: i=evangao.dev@foxmail.com; a=ed25519;
 pk=HtDU+fHDhp/b7yb+opRFNaSEtNxybJRlJ2dM9BnxMwU=
X-Endpoint-Received: by B4 Relay for evangao.dev@foxmail.com/20261125 with auth_id=1956
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

__vec_shift() shifts xtfs->w_saved left by shift elements using
memcpy(). Whenever 2 * shift < savedlen, the source and destination
ranges overlap, which is undefined behavior for memcpy().

This is reachable with the default reorder window of 3
(IPTFS_DEFAULT_REORDER_WINDOW): receiving sequence numbers 1, 5, and 2
leaves w_saved = [-, -, 5] (savedlen == 3), and __reorder_this() calls
__vec_shift(xtfs, 1).

Use memmove() instead.

Fixes: 6be02e3e4f37 ("xfrm: iptfs: handle reordering of received packets")
Cc: stable@vger.kernel.org
Signed-off-by: Yu Gao <evangao.dev@foxmail.com>
---
 net/xfrm/xfrm_iptfs.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/net/xfrm/xfrm_iptfs.c b/net/xfrm/xfrm_iptfs.c
index e6ce1226a..026e0a8d6 100644
--- a/net/xfrm/xfrm_iptfs.c
+++ b/net/xfrm/xfrm_iptfs.c
@@ -1338,8 +1338,8 @@ static void __vec_shift(struct xfrm_iptfs_data *xtfs, u32 shift)
 	if (shift > savedlen)
 		shift = savedlen;
 	if (shift != savedlen)
-		memcpy(xtfs->w_saved, xtfs->w_saved + shift,
-		       (savedlen - shift) * sizeof(*xtfs->w_saved));
+		memmove(xtfs->w_saved, xtfs->w_saved + shift,
+			(savedlen - shift) * sizeof(*xtfs->w_saved));
 	memset(xtfs->w_saved + savedlen - shift, 0,
 	       shift * sizeof(*xtfs->w_saved));
 	xtfs->w_savedlen -= shift;

-- 
Git-157)

