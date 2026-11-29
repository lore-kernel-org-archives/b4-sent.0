From: Dickson Wu <dickson.wu@certik.com>
Date: Sun, 29 Nov 2026 15:30:55 +0000
Subject: [PATCH 6.1.y] rxrpc: Also unshare DATA/RESPONSE packets when paged
 frags are present
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261129-rxrpc-frag-61-v1-1-49b8e1820511@certik.com>
X-B4-Tracking: v=1; b=H4sIAC5FDGsC/1WNzQ6CMBCEX4Xs2UVbYmN9FeKhP1uoMYVs0WAI7
 26rJ4/zZeabDTJxpAzXZgOmV8xxSiWIQwNuNGkgjL5kkCephJAaeeXZYWAzoBJ4drbT2l86Fwj
 KZmYKcf36elCtaN9w++H8tHdyS3XVojWZ0LJJbqwoU/LLND2w8uPfB+z7B0z/GXumAAAA
X-Change-ID: 20261129-rxrpc-frag-61-5cb399d83cfe
In-Reply-To: <2026051117-cassette-storeroom-241e@gregkh>
References: <2026051117-cassette-storeroom-241e@gregkh>
To: stable@vger.kernel.org
Cc: dhowells@redhat.com, jiayuan.chen@linux.dev, imv4bel@gmail.com, 
 torvalds@linux-foundation.org, linux-afs@lists.infradead.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795966254; l=3514;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=OhcqZAGbUP8wJPzC2lQriiCwetIzPFh9pxYjY4sB7sU=;
 b=93M4upNBZayQ0VFZqOHBk9et2Rxy0F0J3CkpEkGuOeGniIW0yQfcvindaCxVzsJEyCRPcPtYz
 l7JuEw2efMKAaBRrSmbg2XsCWMMcizfl3cZz9gWD1xPYkei3ySBXWVs
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Hyunwoo Kim <imv4bel@gmail.com>

commit aa54b1d27fe0c2b78e664a34fd0fdf7cd1960d71 upstream.

The DATA-packet handler in rxrpc_input_call_event() and the RESPONSE
handler in rxrpc_verify_response() copy the skb to a linear one before
calling into the security ops only when skb_cloned() is true.  An skb
that is not cloned but still carries externally-owned paged fragments
(e.g. SKBFL_SHARED_FRAG set by splice() into a UDP socket via
__ip_append_data, or a chained skb_has_frag_list()) falls through to
the in-place decryption path, which binds the frag pages directly into
the AEAD/skcipher SGL via skb_to_sgvec().

Extend the gate to also unshare when skb_has_frag_list() or
skb_has_shared_frag() is true.  This catches the splice-loopback vector
and other externally-shared frag sources while preserving the
zero-copy fast path for skbs whose frags are kernel-private (e.g. NIC
page_pool RX, GRO).  The OOM/trace handling already in place is reused.

Fixes: d0d5c0cd1e71 ("rxrpc: Use skb_unshare() rather than skb_cow_data()")
Cc: stable@vger.kernel.org
Signed-off-by: Hyunwoo Kim <imv4bel@gmail.com>
Reviewed-by: Jiayuan Chen <jiayuan.chen@linux.dev>
Acked-by: David Howells <dhowells@redhat.com>
Signed-off-by: Linus Torvalds <torvalds@linux-foundation.org>
[ adapted to 6.1.y: copy DATA at input; RESPONSE already private ]
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
In 6.1 the unshare happens once in rxrpc_input_packet(), before the
packet is queued, so the extended check goes there. skb_unshare() only
copies cloned skbs, so it becomes skb_copy() and the original is freed.
The RESPONSE half isn't needed here: 6.1 only has rxkad, and
rxkad_verify_response() already copies the response and ticket into
private buffers before decrypting.

Tested on v6.1.193: W=1 build of net/rxrpc/input.o, base vs patched
with the same config, no new warnings. Both kernels booted in a KVM
guest and registered RxRPC. I didn't exercise the shared-frag
decryption path at runtime.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.
---
 net/rxrpc/input.c | 20 +++++++++++---------
 1 file changed, 11 insertions(+), 9 deletions(-)

diff --git a/net/rxrpc/input.c b/net/rxrpc/input.c
index 721d847ba92b..2c9da0978f75 100644
--- a/net/rxrpc/input.c
+++ b/net/rxrpc/input.c
@@ -1313,19 +1313,21 @@ int rxrpc_input_packet(struct sock *udp_sk, struct sk_buff *skb)
 		/* Unshare the packet so that it can be modified for in-place
 		 * decryption.
 		 */
-		if (sp->hdr.securityIndex != 0) {
-			struct sk_buff *nskb = skb_unshare(skb, GFP_ATOMIC);
+		if (sp->hdr.securityIndex != 0 &&
+		    (skb_cloned(skb) ||
+		     skb_has_frag_list(skb) ||
+		     skb_has_shared_frag(skb))) {
+			struct sk_buff *nskb = skb_copy(skb, GFP_ATOMIC);
+
 			if (!nskb) {
-				rxrpc_eaten_skb(skb, rxrpc_skb_unshared_nomem);
+				rxrpc_free_skb(skb, rxrpc_skb_unshared_nomem);
 				goto out;
 			}
 
-			if (nskb != skb) {
-				rxrpc_eaten_skb(skb, rxrpc_skb_received);
-				skb = nskb;
-				rxrpc_new_skb(skb, rxrpc_skb_unshared);
-				sp = rxrpc_skb(skb);
-			}
+			rxrpc_free_skb(skb, rxrpc_skb_freed);
+			skb = nskb;
+			rxrpc_new_skb(skb, rxrpc_skb_unshared);
+			sp = rxrpc_skb(skb);
 		}
 		break;
 

---
base-commit: 1ca1436ccc68275d0b43b6a730b3940fcc46b7c2
change-id: 20261129-rxrpc-frag-61-5cb399d83cfe

Best regards,
--  
Dickson Wu <dickson.wu@certik.com>

