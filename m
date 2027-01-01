From: James Sawyer <james@jamessawyer.co.uk>
Date: Fri, 01 Jan 2027 22:21:47 +0000
Subject: [PATCH net] macsec: drop transmit frames shorter than an Ethernet
 header
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-macsec-short-tx-v1-1-9f97a4b40706@jamessawyer.co.uk>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMwQrCMBAFf6W8swvZKhH9FfGQpqtdwVSyqRRK/
 93YHmdgZoFJVjFcmwVZvmo6pgp8aBCHkJ5C2ldG69qzY8f0DtEkkg1jLlRmOnp/unAfuPMOtfp
 keei8HW9IUnDfpU3dS2L5v7CuP0D3Jpd4AAAA
X-Change-ID: 20270101-macsec-short-tx-366491da1b60
To: Sabrina Dubroca <sd@queasysnail.net>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Hannes Frederic Sowa <hannes@stressinduktion.org>
Cc: netdev@vger.kernel.org, stable@vger.kernel.org, 
 James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798842110; l=3179;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=S0YuWW2wgXvtALSfQReiXIE8gw71CZk2lpW3B5cosm4=;
 b=nrQh7G+IWZOoywk+TqO0fnlW/eWWjGWq8O/13EJMziGa4kJefS9ysJmVeWIJ56Pes+lQGoRZD
 QOsN1Iip37wDdbr90qGfbE4xR4ESKTb2OSQy1ULP/22CMffHZCU55sU
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

macsec_encrypt() works out the plaintext length by subtracting the SecTAG
and ICV lengths from skb->len, and passes the result to the AEAD as an
unsigned length. This assumes that the frame holds at least the two MAC
addresses. If it has fewer than 12 bytes the result is negative, the AEAD
is asked to encrypt almost 4 GiB, and it runs off the end of the
scatterlist:

  KASAN: null-ptr-deref in range [0x0000000000000008-0x000000000000000f]
  RIP: 0010:memcpy_from_scatterwalk+0x132/0x350
  Call Trace:
   <IRQ>
   crypto_aes_gcm_encrypt_nonlinear.isra.0+0x8c7/0xf30
   crypto_aes_gcm_encrypt+0x7a/0xc0
   macsec_start_xmit+0xfe5/0x2100
   dev_hard_start_xmit+0xc6/0x510
   __dev_queue_xmit+0x146a/0x3650
   tcf_mirred_to_dev+0x906/0x1220
   ...
  Kernel panic - not syncing: Fatal exception in interrupt

Two senders are known to get such a frame to a macsec device with
encryption on. AF_XDP in copy mode only refuses empty descriptors. A tc
mirred redirect from a layer 3 device, such as a GRE tunnel, passes on
packets that have no Ethernet header. In the second case the sender of
the tunnel packet chooses the length, so a remote host can crash a
machine that is set up this way.

Commit 1d5e2c57e9ff ("macsec: reject frames that decapsulate into runt
Ethernet frames") added the ETH_HLEN check on receive. Add one on
transmit, before the frame is encrypted. Use pskb_may_pull() because
macsec_encrypt() moves the MAC addresses in the linear area.

Frames of 12 and 13 bytes did not crash and are now dropped as well.

Fixes: c09440f7dcb3 ("macsec: introduce IEEE 802.1AE driver")
Cc: stable@vger.kernel.org
Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
Tested in QEMU with KASAN on mainline 4282ca8931bb, which has the same
macsec.c as net. Without the patch an 11-byte frame panicked the guest
through AF_XDP (3 of 3 runs) and through the mirred redirect (2 of 2).
With it, frames of 0, 1, 11, 12 and 13 bytes were dropped and counted in
tx_dropped, and frames of 14, 15 and 60 bytes were encrypted as before.
Short frames sent to 46 setups of other virtual devices gave no report.

Not tested: real hardware, MACsec offload, and the nft fwd action, which
looks able to pass on the same frames.

I found this bug and wrote the patch and this text with an AI assistant
(Claude), which also ran the tests. I have a reproducer and can send it to
the maintainers off-list.
---
 drivers/net/macsec.c | 6 ++++++
 1 file changed, 6 insertions(+)

diff --git a/drivers/net/macsec.c b/drivers/net/macsec.c
index 57a4e2be2af6f..3f6405a4a4d0c 100644
--- a/drivers/net/macsec.c
+++ b/drivers/net/macsec.c
@@ -3519,6 +3519,12 @@ static netdev_tx_t macsec_start_xmit(struct sk_buff *skb,
 		return NETDEV_TX_OK;
 	}
 
+	if (unlikely(!pskb_may_pull(skb, ETH_HLEN))) {
+		kfree_skb(skb);
+		DEV_STATS_INC(dev, tx_dropped);
+		return NETDEV_TX_OK;
+	}
+
 	len = skb->len;
 	skb = macsec_encrypt(skb, dev);
 	if (IS_ERR(skb)) {

---
base-commit: a3aa9c4fb37098bc972a552399045aedb911300c
change-id: 20270101-macsec-short-tx-366491da1b60

Best regards,
--  
James Sawyer <james@jamessawyer.co.uk>

