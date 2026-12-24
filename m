From: James Sawyer <james@jamessawyer.co.uk>
Date: Thu, 24 Dec 2026 09:09:02 +0000
Subject: [PATCH net] ppp: do not overwrite the frag_list of multilink
 fragments
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-ppp-mp-v1-1-87254b45932a@jamessawyer.co.uk>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIyMT3YKCAt3cAl2ztOQkMwtjI1MDE0sloOKCotS0zAqwQdFKeaklSrE
 QweLSpKzU5BKQEUq1tQAgiJdwbwAAAA==
X-Change-ID: 20261224-ppp-mp-6fcb68325049
To: Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Paul Mackerras <paulus@ozlabs.org>
Cc: Qingfang Deng <qingfang.deng@linux.dev>, linux-ppp@vger.kernel.org, 
 netdev@vger.kernel.org, stable@vger.kernel.org, 
 James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798103344; l=2882;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=uNpGjP5860GtVYYHxhRzCzKWKHsfu70iMxTro7TA91s=;
 b=9zniERpDkvxRMYdHxV3RavXilX9AzTRqcWYJHSZJRrtQ/ZG/rG/Eab6zWR2vL1pDYJJmp+tGq
 cbEe7Fy9CEEAG67ssWDdh+yg3/9OowHdETkV0BpcIbukP+Hs7VYwgjN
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

Linearize such fragments when they are received. Also unclone the skb,
because ppp_mp_reconstruct() writes to its shared info.

Reproduced over L2TPv2 in a VM on mainline as of 22 December 2026, also
with a CHAP-authenticated pppd session, and on a distribution 7.0 kernel.
With this patch the same packets are delivered intact. A reproducer is
available to maintainers on request.

This issue was found and the fix written with AI assistance (Claude).

Fixes: 212bfb9e94e8 ("ppp: Reconstruct fragmented packets using frag lists instead of copying.")
Cc: stable@vger.kernel.org
Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
Tested on commit 82b2a2eebc with KASAN, using network namespaces in one VM.
Fragment list support was turned off on the outgoing veth device, because
veth has it and physical NICs generally do not. PPTP and L2TPv3 use the
same receive path but were not tested.
---
 drivers/net/ppp/ppp_generic.c | 7 +++++++
 1 file changed, 7 insertions(+)

diff --git a/drivers/net/ppp/ppp_generic.c b/drivers/net/ppp/ppp_generic.c
index bf8885314465..4a2f31c71511 100644
--- a/drivers/net/ppp/ppp_generic.c
+++ b/drivers/net/ppp/ppp_generic.c
@@ -2703,6 +2703,13 @@ ppp_receive_mp_frame(struct ppp *ppp, struct sk_buff *skb, struct channel *pch)
 	if (!pskb_may_pull(skb, mphdrlen + 1) || ppp->mrru == 0)
 		goto err;		/* no good, throw it away */
 
+	/* ppp_mp_reconstruct() chains the following fragments on the frag_list
+	 * of the first one: it must be empty and not shared with a clone.
+	 */
+	if (skb_unclone(skb, GFP_ATOMIC) ||
+	    (skb_has_frag_list(skb) && skb_linearize(skb)))
+		goto err;
+
 	/* Decode sequence number and begin/end bits */
 	if (ppp->flags & SC_MP_SHORTSEQ) {
 		seq = ((skb->data[2] & 0x0f) << 8) | skb->data[3];

---
base-commit: 4fce10a18a46651e1994b112e8fb44038d1c02b3
change-id: 20261224-ppp-mp-6fcb68325049

Best regards,
--  
James Sawyer <james@jamessawyer.co.uk>

