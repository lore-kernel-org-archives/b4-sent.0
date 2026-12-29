From: James Sawyer <james@jamessawyer.co.uk>
Date: Tue, 29 Dec 2026 14:43:01 +0000
Subject: [PATCH net v2 1/2] ppp: do not overwrite the frag_list of
 multilink fragments
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-ppp-mp-v2-1-1c8347fdf5d7@jamessawyer.co.uk>
References: <20261229-ppp-mp-v2-0-1c8347fdf5d7@jamessawyer.co.uk>
In-Reply-To: <20261229-ppp-mp-v2-0-1c8347fdf5d7@jamessawyer.co.uk>
To: Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Paul Mackerras <paulus@ozlabs.org>
Cc: Qingfang Deng <qingfang.deng@linux.dev>, linux-ppp@vger.kernel.org, 
 netdev@vger.kernel.org, stable@vger.kernel.org, 
 James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798555385; l=2660;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=SjnaGthNm70NMF6KTlBc8At4gS+tsh86LGvfhI1qag8=;
 b=ZwKd/nWtWB0VzeWNmG1EpLVwLFmfhnhBBtaTjy+tKV9nHfggTf4/LzA8D/uaJKadUWj/PAuen
 msK6U/jmFWkDoRP10mBpfNbGUf4lcYNycLwwZoa6gcr5H7N//K1RbPr
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ppp_mp_reconstruct() rebuilds a packet by storing the second and later
fragments in the frag_list of the first one. It assumes that this list is
empty. It is not when the first fragment arrived in an outer packet that
was itself reassembled by IP defragmentation, for example with L2TP over
UDP: its own data is then on the frag_list.

The old list is overwritten, but skb->len still counts its bytes. When the
packet is forwarded to a device without NETIF_F_FRAGLIST, skb_linearize()
runs out of data and the kernel panics:

  kernel BUG at net/core/skbuff.c:3058!
  RIP: 0010:__pskb_pull_tail+0xe3/0x550
  Call Trace:
   __skb_linearize
   validate_xmit_skb
   ip_forward
  Kernel panic - not syncing: Fatal exception in interrupt

The PPP peer controls the fragmentation of the outer packets, so an
authenticated peer can trigger this when multilink is enabled and was
negotiated.

Linearize such fragments when they are received. Unclone other first
fragments, because ppp_mp_reconstruct() writes to their shared info.
Frames that hold a complete packet are not chained and need neither.

Reproduced over L2TPv2 in a VM on mainline as of 22 December 2026, also
with a CHAP-authenticated pppd session, and on a distribution 7.0 kernel.
With this patch the same packets are delivered intact. A reproducer is
available to maintainers on request.

This issue was found and the fix written with AI assistance (Claude).

Fixes: 212bfb9e94e8 ("ppp: Reconstruct fragmented packets using frag lists instead of copying.")
Cc: stable@vger.kernel.org
Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
 drivers/net/ppp/ppp_generic.c | 14 ++++++++++++++
 1 file changed, 14 insertions(+)

diff --git a/drivers/net/ppp/ppp_generic.c b/drivers/net/ppp/ppp_generic.c
index bf8885314465..5264bc6f17a7 100644
--- a/drivers/net/ppp/ppp_generic.c
+++ b/drivers/net/ppp/ppp_generic.c
@@ -2745,6 +2745,20 @@ ppp_receive_mp_frame(struct ppp *ppp, struct sk_buff *skb, struct channel *pch)
 		return;
 	}
 
+	/* ppp_mp_reconstruct() chains the following fragments on the frag_list
+	 * of the first one, which must be empty and not shared with a clone.
+	 * Linearize the others too, so that frag_lists do not nest.
+	 */
+	if ((PPP_MP_CB(skb)->BEbits & (B | E)) != (B | E)) {
+		if (skb_has_frag_list(skb)) {
+			if (skb_linearize(skb))
+				goto err;
+		} else if ((PPP_MP_CB(skb)->BEbits & B) &&
+			   skb_unclone(skb, GFP_ATOMIC)) {
+			goto err;
+		}
+	}
+
 	/*
 	 * Reevaluate minseq, the minimum over all channels of the
 	 * last sequence number received on each channel.  Because of

-- 
2.98.0

