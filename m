From: Igor Velkov <iav@iav.lv>
Date: Wed, 30 Dec 2026 04:57:04 +0000
Subject: [PATCH] net: mvneta: return the RX buffer after the packet is
 processed
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-b4-mvneta-rx-free-v1-1-d4437f907b85@iav.lv>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3MQQqAIBBA0avErBsojciuEi3UxppFFmNIEN09a
 fkW/z+QSJgSjNUDQpkTH7GgrSvwm40rIS/FoBrVt0o36Drcc6TLotwYhAi90844482gOyjdKRT
 4/p/T/L4fyEtBlWMAAAA=
X-Change-ID: 20261230-b4-mvneta-rx-free-cb3b9b9c9834
To: Stefan Roese <stefan.roese@mailbox.org>, 
 u-boot@lists.u-boot-project.org
Cc: Jerome Forissier <jerome.forissier@arm.com>, 
 Tom Rini <trini@konsulko.com>, Thomas Perrot <thomas.perrot@bootlin.com>, 
 Igor Velkov <iav@iav.lv>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=3122; i=iav@iav.lv;
 h=from:subject:message-id; bh=jfxLheZ0qRfvTyrUOuvAvA/3Yr2aDWWV2Hg4HSBkG8U=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNkm/Yra8y+9EpJeJbdv67tttx16dEKcZM9P0Vww48r7T
 zysx3h4OkpZGMS4GGTFFFkmHNK4lbHk6l9/D/MHMHNYmUCGMHBxCsBE3n9kZLjbvXL51DsvXrTK
 2E/U3XpY9OVcxX6dg99MeLb/kd1ZsK6DkeEaM+vJ05NPxh05x5ToLnPw4k8vU+eSecXzLO9XzT1
 /0ZkPAA==
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mvneta_recv() gives the descriptor back to the hardware before the
network stack has read the packet. When the ring is full, the next frame
is written over the packet that is still being read.

The TCP checksum turns most of these into retransmissions, but not all:
large downloads are occasionally corrupted.

Add free_pkt() and return the descriptor there. Return -EAGAIN when
there is no packet, so that free_pkt() is not called.

On Helios4 (Armada 388), downloading 600 MiB with the lwIP wget at
1 Gbit/s, a debug counter in the driver showed about 3% of the packets
overwritten while in use, now none. With a file whose TCP checksum stays
valid when parts of two segments are mixed, 3 of 3 downloads were
corrupted, now 0 of 10.

Fixes: e3b9c98a23ca ("net: mvneta: Convert to driver model")
Signed-off-by: Igor Velkov <iav@iav.lv>
---
Tested with the lwIP and the legacy wget. Not tested with a DSA switch.
---
 drivers/net/mvneta.c | 24 +++++++++++++-----------
 1 file changed, 13 insertions(+), 11 deletions(-)

diff --git a/drivers/net/mvneta.c b/drivers/net/mvneta.c
index 3c0848fad7e..e0474fb2d8e 100644
--- a/drivers/net/mvneta.c
+++ b/drivers/net/mvneta.c
@@ -1512,7 +1512,7 @@ static int mvneta_recv(struct udevice *dev, int flags, uchar **packetp)
 	struct mvneta_port *pp = dev_get_priv(dev);
 	int rx_done;
 	struct mvneta_rx_queue *rxq;
-	int rx_bytes = 0;
+	int rx_bytes = -EAGAIN;
 
 	/* get rx queue */
 	rxq = mvneta_rxq_handle_get(pp, rxq_def);
@@ -1533,10 +1533,7 @@ static int mvneta_recv(struct udevice *dev, int flags, uchar **packetp)
 		if (!mvneta_rxq_desc_is_first_last(rx_status) ||
 		    (rx_status & MVNETA_RXD_ERR_SUMMARY)) {
 			mvneta_rx_error(pp, rx_desc);
-			/*
-			 * Only mark one descriptor as free since only one
-			 * was processed, same as the success path below
-			 */
+			/* free_pkt() is not called after an error */
 			mvneta_rxq_desc_num_update(pp, rxq, 1, 1);
 			return -EIO;
 		}
@@ -1551,17 +1548,21 @@ static int mvneta_recv(struct udevice *dev, int flags, uchar **packetp)
 		 * located in a uncached memory region
 		 */
 		*packetp = data + pp->dma_base;
-
-		/*
-		 * Only mark one descriptor as free
-		 * since only one was processed
-		 */
-		mvneta_rxq_desc_num_update(pp, rxq, 1, 1);
 	}
 
 	return rx_bytes;
 }
 
+static int mvneta_free_pkt(struct udevice *dev, uchar *packet, int length)
+{
+	struct mvneta_port *pp = dev_get_priv(dev);
+	struct mvneta_rx_queue *rxq = mvneta_rxq_handle_get(pp, rxq_def);
+
+	mvneta_rxq_desc_num_update(pp, rxq, 1, 1);
+
+	return 0;
+}
+
 static int mvneta_probe(struct udevice *dev)
 {
 	struct mvneta_port *pp = dev_get_priv(dev);
@@ -1652,6 +1653,7 @@ static const struct eth_ops mvneta_ops = {
 	.start		= mvneta_start,
 	.send		= mvneta_send,
 	.recv		= mvneta_recv,
+	.free_pkt	= mvneta_free_pkt,
 	.stop		= mvneta_stop,
 	.write_hwaddr	= mvneta_write_hwaddr,
 };

---
base-commit: 1f8da958b8a043e343d6e4e20cde117f9b456116
change-id: 20261230-b4-mvneta-rx-free-cb3b9b9c9834

Best regards,
-- 
Igor Velkov <iav@iav.lv>

