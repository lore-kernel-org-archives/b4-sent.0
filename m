From: =?utf-8?q?Orkun_Emin_Sar=C4=B1?= <sariorkunemin@gmail.com>
Date: Tue, 08 Dec 2026 15:09:54 +0300
Subject: [PATCH] usb: dwc2: don't drain one word too many from the RX FIFO
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261208-dwc2-rx-drain-v1-1-8ad7a9051cd6@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ7CIBBA0auQWTsJUCLGqxgXFAYdF2gGtU0Id
 y/W5Vv836CSMFU4qwZCX678LAPmoCDeQ7kRchoGq+3RWH3CtESLsmKSwAVJO+ezn0KaPIzmJZR
 53X+X69/1Mz8ovn8T6H0DoLnqmnEAAAA=
X-Change-ID: 20261208-dwc2-rx-drain-e0447f73ad37
To: Minas Harutyunyan <hminas@synopsys.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Haofeng Li <lihaofeng@kylinos.cn>
Cc: linux-usb@vger.kernel.org, linux-kernel@vger.kernel.org, 
 =?utf-8?q?Orkun_Emin_Sar=C4=B1?= <sariorkunemin@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796731794; l=1851;
 i=sariorkunemin@gmail.com; s=20261103; h=from:subject:message-id;
 bh=klevGYjEkzU8ZjFqsLgqQEUtQC806xf5pyec8dL38UQ=;
 b=O0Q2/pQNSapx77fN3qyvKhUMC9vRc9eb75JznIb7DWEIoQiYnGhVF7blfs/UHNXOD9hlwblGT
 6qLuLFI1hknBofDKI6bjpE+NJ2PuWrOTrXVo/DGS3FC6I3OC1L/wJy/
X-Developer-Key: i=sariorkunemin@gmail.com; a=ed25519;
 pk=MJ3Y3somkGDQVAXOSR189QAqWOcfzYCRkL1cSQgJXnE=
X-Endpoint-Received: by B4 Relay for sariorkunemin@gmail.com/20261103 with auth_id=1408
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When an OUT packet is larger than the space left in the request,
dwc2_hsotg_rx_data() reads DIV_ROUND_UP(max_req, 4) words into the
request and then drains DIV_ROUND_UP(size - max_req, 4) more words.
If max_req is not a multiple of 4, the word holding the last bytes of
the request also holds the first dropped bytes, so the total is one
word more than the packet holds. For example, a 64-byte packet with one
byte of request space left reads 1 + 16 = 17 words from a 16-word
packet. The extra read takes a word from the next packet, and later
packets on that endpoint stay out of step with their GRXSTS entries.

Drain only the words of the packet that have not been read yet.

Found with AI-assisted code review (Claude Code).

Fixes: 44969e9a46ff ("usb: dwc2: truncate PIO RX FIFO reads to the request's remaining space")
Signed-off-by: Orkun Emin Sarı <sariorkunemin@gmail.com>
---
No reproducer was run and the fix is not runtime-tested. Build-tested
with LLVM=1 W=1 and USB_DWC2=m, USB_DWC2_PERIPHERAL=y.
---
 drivers/usb/dwc2/gadget.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/usb/dwc2/gadget.c b/drivers/usb/dwc2/gadget.c
index 6c8a9f05ff..cb3bc920a8 100644
--- a/drivers/usb/dwc2/gadget.c
+++ b/drivers/usb/dwc2/gadget.c
@@ -2334,7 +2334,7 @@ static void dwc2_hsotg_rx_data(struct dwc2_hsotg *hsotg, int ep_idx, int size)
 		 */
 		dev_dbg(hsotg->dev, "%s: packet %d > request space %d, dropping %d\n",
 			__func__, to_read, max_req, to_read - max_req);
-		drain = DIV_ROUND_UP(to_read - max_req, 4);
+		drain = DIV_ROUND_UP(to_read, 4) - DIV_ROUND_UP(max_req, 4);
 		to_read = max_req;
 	}
 

---
base-commit: 6628e7d4c6b25c8d18f1345e3a20d21829aae7e4
change-id: 20261208-dwc2-rx-drain-e0447f73ad37

Best regards,
--  
Orkun Emin Sarı <sariorkunemin@gmail.com>

