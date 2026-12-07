From: Zijie Zhao <zzjas98@gmail.com>
Date: Mon, 07 Dec 2026 16:12:39 -0600
Subject: [PATCH net] net: usb: smsc95xx: check for a full RX header in each
 loop iteration
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-kbug-l1971-v1-1-3881e192f2a2@gmail.com>
X-B4-Tracking: v=1; b=H4sIAFcvF2sC/yWMQQqDMBQFryJvbeAngqFeRVwk6df+KqkkWgri3
 Zva5QzMHMichDO66kDit2R5xQK6rhAeLk6s5F4YhkyrDVk1+31Si75ZrZzzZEPjqSGHEqyJR/l
 csx6RNwx/mXf/5LD9NjjPL/2+3qdzAAAA
X-Change-ID: 20261207-kbug-l1971-aab07c3b030a
To: Steve Glendinning <steve.glendinning@shawell.net>, 
 UNGLinuxDriver@microchip.com
Cc: Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 netdev@vger.kernel.org, linux-usb@vger.kernel.org, 
 Zijie Zhao <zzjas98@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796681560; l=1600;
 i=zzjas98@gmail.com; s=20261126; h=from:subject:message-id;
 bh=QkYEdlDGbC4YA/Fj2pxg5alGztFk14QplPg9iPQgn1w=;
 b=RcKrgWcmDxH0WAVjBYb+hhuqd9EadJNhKvndEGbvhjm1njVJMtG7VJzqR1i5FfNR15h2Sd3eh
 EvhXrKhGsykAchdlufDD8yoVkoYlAFY14bjlPiwdzZmUI88ijHrNZml
X-Developer-Key: i=zzjas98@gmail.com; a=ed25519;
 pk=JH1SXIjc6vLfCjl6NzH9q8FTNJnOj4FyHWYhz1uELOE=
X-Endpoint-Received: by B4 Relay for zzjas98@gmail.com/20261126 with auth_id=1645
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A short trailing fragment in the URB buffer makes smsc95xx_rx_fixup()
read the next status word past the received data. If the length
decoded from it is zero, no bytes are consumed and the loop spins
forever in usbnet's softirq receive path.

Check the remaining length before each header read.

Found by a static analysis tool.

Fixes: 2f7ca802bdae ("net: Add SMSC LAN9500 USB2.0 10/100 ethernet adapter driver")
Signed-off-by: Zijie Zhao <zzjas98@gmail.com>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/net/usb/smsc95xx.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/net/usb/smsc95xx.c | 6 ++++++
 1 file changed, 6 insertions(+)

diff --git a/drivers/net/usb/smsc95xx.c b/drivers/net/usb/smsc95xx.c
index 130a460c1f54..0e0d778095d5 100644
--- a/drivers/net/usb/smsc95xx.c
+++ b/drivers/net/usb/smsc95xx.c
@@ -1888,6 +1888,12 @@ static int smsc95xx_rx_fixup(struct usbnet *dev, struct sk_buff *skb)
 		unsigned char *packet;
 		u16 size;
 
+		if (unlikely(skb->len < 4 + NET_IP_ALIGN)) {
+			netif_dbg(dev, rx_err, dev->net,
+				  "short header len=%u\n", skb->len);
+			return 0;
+		}
+
 		header = get_unaligned_le32(skb->data);
 		skb_pull(skb, 4 + NET_IP_ALIGN);
 		packet = skb->data;

---
base-commit: 654084d994427e8c77dad06a906f851b4c1759c3
change-id: 20261207-kbug-l1971-aab07c3b030a

Best regards,
--  
Zijie Zhao <zzjas98@gmail.com>

