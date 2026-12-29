From: Maksim Kukuruza <cyeteam@proton.me>
Date: Tue, 29 Dec 2026 12:54:22 +0400
Subject: [PATCH net] net: usb: r8152: Avoid adding an empty RX fragment
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-r8152-empty-rx-frag-v1-1-0a07934d8b4a@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMwQqDMBAFf0Xe2YVkwWL7K+LB2tVuoVE2sSjiv
 zetxxmY2RHFVCJuxQ6Tj0adQgZfFuifXRiF9JEZ7Pjima9kta+Y5D2njWylwbqRnHMeuZhNBl3
 /twZBEtpTxuX+kj79PjiOL3oSGRZ0AAAA
X-Change-ID: 20261229-r8152-empty-rx-frag-0001
To: Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: Hayes Wang <hayeswang@realtek.com>, linux-usb@vger.kernel.org, 
 netdev@vger.kernel.org, Maksim Kukuruza <cyeteam@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798534461; l=2187;
 i=cyeteam@proton.me; s=proton; h=from:subject:message-id;
 bh=6Xh1DNoZFeO0TW9JS2+L82vd/DwiwrJDcpiBrUYzcrs=;
 b=gRvMIhMyTYvO6Sc3BWHlDt0Nb3LG3B/XFETIYeeflG63h+smvJA+F5LKzDwaOxZ3NgWyRH3fA
 OkIX2dOZYDBCI65Z0YjHdC5yMrjS+2dWo9jnfjaXrGquFqTqsuKdulB
X-Developer-Key: i=cyeteam@proton.me; a=ed25519;
 pk=uUJG+WREb5BxI+5gcvuWh+gdI+boUQNjJ4NhBkL1ptI=
X-Endpoint-Received: by B4 Relay for cyeteam@proton.me/proton with auth_id=1847
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When an aggregate runs past the NAPI budget, rx_bottom() copies
tp->rx_copybreak bytes into a fresh skb so the driver can queue it in
tp->rx_queue. If a spare aggregate is available and the frame is exactly
tp->rx_copybreak bytes long after stripping FCS, that copy consumes the
whole frame and leaves len at zero.

Commit 788d30daa8f9 ("r8152: use napi_gro_frags") removed the remaining
length check before skb_add_rx_frag() and get_page(). As a result,
rx_bottom() attaches a zero-length fragment and holds an extra page
reference on agg->page until the skb is freed.

Only attach the fragment and take the page reference when len is non-zero.
Leave the strict tp->rx_copybreak > len check alone, since a frame of
rx_copybreak bytes still belongs on the napi_gro_frags() path when NAPI
budget is left.

I checked the extracted branch in a host C test built with GCC and Clang
for 255, 256, and 257 byte frames across budget and spare-buffer states,
including allocation failure, and build-tested r8152 with GCC and Clang at
W=1. This was not tested on USB hardware.

OpenAI Codex assisted with the patch, host test, and commit message.

Fixes: 788d30daa8f9 ("r8152: use napi_gro_frags")
Signed-off-by: Maksim Kukuruza <cyeteam@proton.me>
---
 drivers/net/usb/r8152.c | 10 ++++++----
 1 file changed, 6 insertions(+), 4 deletions(-)

diff --git a/drivers/net/usb/r8152.c b/drivers/net/usb/r8152.c
index 0cbcee527..6bf3b3bb4 100644
--- a/drivers/net/usb/r8152.c
+++ b/drivers/net/usb/r8152.c
@@ -3080,10 +3080,12 @@ static int rx_bottom(struct r8152 *tp, int budget)
 								       netdev);
 				}
 
-				skb_add_rx_frag(skb, 0, agg->page,
-						agg_offset(agg, rx_data),
-						len, SKB_DATA_ALIGN(len));
-				get_page(agg->page);
+				if (len) {
+					skb_add_rx_frag(skb, 0, agg->page,
+							agg_offset(agg, rx_data),
+							len, SKB_DATA_ALIGN(len));
+					get_page(agg->page);
+				}
 			} else {
 				memcpy(skb->data, rx_data, len);
 				skb_put(skb, len);

---
base-commit: a786e9f71866ac875e994e166e555e1da57042c4
change-id: 20261229-r8152-empty-rx-frag-0001

Best regards,
--  
Maksim Kukuruza <cyeteam@proton.me>

