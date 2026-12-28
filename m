From: Matt Cabrices <mattcabrices@gmail.com>
Date: Sun, 27 Dec 2026 19:37:57 -0500
Subject: [PATCH bluetooth-next 2/3] Bluetooth: L2CAP: Fix reassembly of
 frames close to 64 KiB
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-bluetooth-l2cap-reassembly-v1-2-d57f96131c07@gmail.com>
References: <20261227-bluetooth-l2cap-reassembly-v1-0-d57f96131c07@gmail.com>
In-Reply-To: <20261227-bluetooth-l2cap-reassembly-v1-0-d57f96131c07@gmail.com>
To: Marcel Holtmann <marcel@holtmann.org>, 
 Luiz Augusto von Dentz <luiz.dentz@gmail.com>
Cc: linux-bluetooth@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Haipeng Lin <jimmie.lin@gmail.com>, Matt Cabrices <mattcabrices@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798418275; l=1952;
 i=mattcabrices@gmail.com; s=20261227; h=from:subject:message-id;
 bh=b1LGVfOWP09sqVTLw0eiOrQsrAaGVlcBn18OBTSiGro=;
 b=ip3mH4lG9Dqk2kJDAZ8b9FDaTgOq7nlhrfmYYZRg6Ddrw+Std2RoCMiRASDaE5gqenQXtnDRI
 2jaf7tDJtcoDLd+frqI3j44WzFNNms7QUJzePbto7B09dWJanV+5l8v
X-Developer-Key: i=mattcabrices@gmail.com; a=ed25519;
 pk=O3EYwFJ6RGuQV3rCuhEBLpdFyMKFDsZy/HLXUaj1LU8=
X-Endpoint-Received: by B4 Relay for mattcabrices@gmail.com/20261227 with auth_id=2005
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

l2cap_recv_frag() takes the size of the whole frame as u16, but that is the
length field plus the header of 4 bytes. If the length field is 65532 or
more, the size wraps to 0 to 3. The buffer for the frame is then allocated
with that size, conn->rx_len does not match it, and the frame is lost. The
next fragment may even be taken for the rest of the length field.

Take the size as unsigned int. conn->rx_len is a u32 already.

Tested in QEMU and on an MT6835 tablet, with a virtual controller and
frames of 65531 to 65535 bytes on the signaling channel, which have to be
answered with a command reject. Without this patch, the answer is missing
from 65532 bytes on.

Found by Gemini 4 Neon (Google) in a review. Patch, test and changelog
written with Claude (Anthropic).

Fixes: 4d7ea8ee90e4 ("Bluetooth: L2CAP: Fix handling fragmented length")
Cc: Haipeng Lin <jimmie.lin@gmail.com>
Signed-off-by: Matt Cabrices <mattcabrices@gmail.com>
---
 net/bluetooth/l2cap_core.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/net/bluetooth/l2cap_core.c b/net/bluetooth/l2cap_core.c
index 5c806375f..70c82717c 100644
--- a/net/bluetooth/l2cap_core.c
+++ b/net/bluetooth/l2cap_core.c
@@ -8556,7 +8556,7 @@ static void l2cap_security_cfm(struct hci_conn *hcon, u8 status, u8 encrypt)
 
 /* Append fragment into frame respecting the maximum len of rx_skb */
 static int l2cap_recv_frag(struct l2cap_conn *conn, struct sk_buff *skb,
-			   u16 len)
+			   unsigned int len)
 {
 	if (!conn->rx_skb) {
 		/* Allocate skb for the complete frame (with header) */
@@ -8571,7 +8571,7 @@ static int l2cap_recv_frag(struct l2cap_conn *conn, struct sk_buff *skb,
 	}
 
 	/* Copy as much as the rx_skb can hold */
-	len = min_t(u16, len, skb->len);
+	len = min(len, skb->len);
 	skb_copy_from_linear_data(skb, skb_put(conn->rx_skb, len), len);
 	skb_pull(skb, len);
 	conn->rx_len -= len;

-- 
2.98.0

