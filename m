From: Yu Gao <evangao.dev@foxmail.com>
Date: Tue, 22 Dec 2026 13:16:32 +0800
Subject: [PATCH ipsec 3/3] xfrm: iptfs: fix off-by-one window shift in
 __reorder_drop()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-b4-wave1b-iptfs-v1-3-f0ccb2f9f18c@foxmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797916590; l=1831;
 i=evangao.dev@foxmail.com; s=20261125; h=from:subject:message-id;
 bh=R9FjaSU15V1NatqbWvIT6CBS0tqQPN7VadPy9yIA6bA=;
 b=sG2hwrWllI624D4a5uHnqxUfjfhiALeEWT6+Om7x/7XyAEbP+YEiHqtRSUs0JXbMtH2MVbEGu
 Gs170nBo4nhArxY97Egfpn8dBo6jrgKmyyknJLG2ZGgo7v0/OeCe/Sv
X-Developer-Key: i=evangao.dev@foxmail.com; a=ed25519;
 pk=HtDU+fHDhp/b7yb+opRFNaSEtNxybJRlJ2dM9BnxMwU=
X-Endpoint-Received: by B4 Relay for evangao.dev@foxmail.com/20261125 with auth_id=1956
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In the receive reorder window, xtfs->w_saved[i] holds sequence number
xtfs->w_wantseq + 1 + i. When __reorder_drop() skips the timed-out
packet at w_wantseq and handles count entries in w_saved, it advances
w_wantseq by 1 + count, but only shifts w_saved by count instead of
count + 1.

Any unexpired packets remaining in w_saved are then left one slot too
far to the right. For example, with reorder_window == 3 and
w_wantseq == 2, if w_saved = [seq 3 (T1), empty (T2), seq 5 (T2)] and
the timer fires at T1 <= now < T2, __reorder_drop() flushes seq 3,
advances w_wantseq to 4, and calls __vec_shift(xtfs, 1), leaving seq 5
at index 1 (seq 6). When seq 4 arrives, seq 5 is not flushed, and seq 6
is dropped as a duplicate.

Call __vec_shift(xtfs, count + 1) to match __reorder_this() and the
existing comment. When count == savedlen, __vec_shift() clamps the
shift to savedlen. Tested over veth/netns with the 1, 3, 5, 4, 6
sequence above.

Fixes: 6be02e3e4f37 ("xfrm: iptfs: handle reordering of received packets")
Cc: stable@vger.kernel.org
Signed-off-by: Yu Gao <evangao.dev@foxmail.com>
---
 net/xfrm/xfrm_iptfs.c | 7 +++----
 1 file changed, 3 insertions(+), 4 deletions(-)

diff --git a/net/xfrm/xfrm_iptfs.c b/net/xfrm/xfrm_iptfs.c
index 026e0a8d6..02ba42d47 100644
--- a/net/xfrm/xfrm_iptfs.c
+++ b/net/xfrm/xfrm_iptfs.c
@@ -1381,12 +1381,11 @@ static u32 __reorder_drop(struct xfrm_iptfs_data *xtfs, struct list_head *list)
 outerdone:
 
 	count = s - xtfs->w_saved;
-	if (count) {
+	if (count)
 		xtfs->w_wantseq += count;
 
-		/* Shift handled slots plus final empty slot into slot 0. */
-		__vec_shift(xtfs, count);
-	}
+	/* Shift handled slots plus final empty slot into slot 0. */
+	__vec_shift(xtfs, count + 1);
 
 	if (xtfs->w_savedlen) {
 set_timer:

-- 
Git-157)

