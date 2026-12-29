From: James Sawyer <james@jamessawyer.co.uk>
Date: Tue, 29 Dec 2026 14:43:02 +0000
Subject: [PATCH net v2 2/2] ppp: fix use-after-free of the multilink queue
 head
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-ppp-mp-v2-2-1c8347fdf5d7@jamessawyer.co.uk>
References: <20261229-ppp-mp-v2-0-1c8347fdf5d7@jamessawyer.co.uk>
In-Reply-To: <20261229-ppp-mp-v2-0-1c8347fdf5d7@jamessawyer.co.uk>
To: Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Paul Mackerras <paulus@ozlabs.org>
Cc: Qingfang Deng <qingfang.deng@linux.dev>, linux-ppp@vger.kernel.org, 
 netdev@vger.kernel.org, stable@vger.kernel.org, 
 Sashiko <sashiko-bot@kernel.org>, James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798555385; l=1754;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=9qcfWbb0HP/vsZY2n/cXNSl4ZXsNvlKt4djn32e1uB0=;
 b=HwznxflfpEMCI3KJYcWrGNawBZJBceGCXu7hZ4MoN2n0I2BfZ8dz4txzT5cN/vjkfu/bx6IfR
 HfQe1kYpVC7CZC1VqS0fHIKX9EHyv6FdnLBbRPH+7C8CXW3Bd00cA8P
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When ppp_mp_reconstruct() finds a fragment with a sequence number before
the expected one, it frees the fragment and continues. If that fragment
is the first on the queue, head still points to it. head is then
dereferenced when a later fragment completes a packet.

A PPP peer can cause this with a duplicate sequence number when the
bundle has two channels:

  ppp0: ppp_mp_reconstruct bad seq 2 < 3
  BUG: KASAN: slab-use-after-free in ppp_input+0xa18/0xec0
  Read of size 1 at addr ffff888001b05b6c by task python3/231

ppp_mp_reconstruct() is inlined in ppp_input() here. The kernel panicked
right after these reports in both test runs. With this patch it survives
the same fragments and delivers the packets that follow.

Move head to the new start of the queue before freeing the fragment.

The fix was written and tested with AI assistance (Claude).

Fixes: d52344a7ae8a ("ppp: Use SKB queue abstraction interfaces in fragment processing.")
Cc: stable@vger.kernel.org
Reported-by: Sashiko <sashiko-bot@kernel.org>
Closes: https://lore.kernel.org/netdev/179844971018.179043.15342045624587635919@kernel.org/
Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
 drivers/net/ppp/ppp_generic.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/drivers/net/ppp/ppp_generic.c b/drivers/net/ppp/ppp_generic.c
index 5264bc6f17a7..d05c03222971 100644
--- a/drivers/net/ppp/ppp_generic.c
+++ b/drivers/net/ppp/ppp_generic.c
@@ -2852,6 +2852,8 @@ ppp_mp_reconstruct(struct ppp *ppp)
 			netdev_err(dev, "ppp_mp_reconstruct bad seq %u < %u\n",
 				   PPP_MP_CB(p)->sequence, seq);
 			__skb_unlink(p, list);
+			if (p == head)
+				head = skb_peek(list);
 			kfree_skb(p);
 			continue;
 		}

-- 
2.98.0

