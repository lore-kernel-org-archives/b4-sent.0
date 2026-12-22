From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Tue, 22 Dec 2026 18:04:44 +0800
Subject: [PATCH wireless-next] wifi: brcmfmac: msgbuf: bound the ioctl
 response copy
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-brcmfmac-msgbuf-ioctl-resp-len-v1-1-cae05246aa55@gmail.com>
X-B4-Tracking: v=1; b=H4sIADtLKmsC/4WNWw6CMBBFt0Lm20lsE5G4FeNHW6YwphTSKUpC2
 LutLsD7d+48zg5CiUng1uyQ6MXCcyygTg240cSBkPvCoM+6VVprtMlNfjIOJxns6pFnlwMmkgU
 DRbx0SrXdVfUlUJ4siTxvX8Ed3pwokAhG2jI8fmNZ7ZNcrpJ6YI1QkZjoxlr90dVtOI4Ph7rPJ
 ccAAAA=
X-Change-ID: 20261222-brcmfmac-msgbuf-ioctl-resp-len-58116871dddd
To: Arend van Spriel <arend.vanspriel@broadcom.com>
Cc: linux-wireless@vger.kernel.org, Maoyi Xie <maoyixie.tju@gmail.com>, 
 brcm80211@lists.linux.dev, brcm80211-dev-list.pdl@broadcom.com
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797933883; l=2063;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=h6zoQX7NMqlJI9izCgovj5fApiBjP6WrxFMb0x2wEPg=;
 b=R0ns7atm6DVVx2A+tiv2DdlvIBNNAP9Tz34kXfWOxrJiGpEmxDwW9WXP58X43gGcV53bynhFz
 LcXDVA6rC2UAdeOW0v4ZpjCgJRzfD21t34zgfpzftaBQ+0AbI+9VXB2
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

brcmf_msgbuf_query_dcmd() takes the packet id and the length of an ioctl
response from the device without checking the length against skb->len.
rx_pktids also holds the 2048-byte rx data buffers. If the device
returns the id of such a buffer with a longer response, a request of
more than 2048 bytes reads past the buffer. Vendor commands and long
multicast lists can be that large.

Return -EBADF if the copy would be longer than the buffer.

Found with a CodeQL-based static analysis tool that we are developing.
Reproduced in a userspace harness under AddressSanitizer. Not tested on
hardware.

Fixes: 9a1bb60250d2 ("brcmfmac: Adding msgbuf protocol.")
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I used Claude through Claude Code to help write and test this patch.
The prompts asked it to check the CodeQL report, write the fix and run it
in the harness.
---
 drivers/net/wireless/broadcom/brcm80211/brcmfmac/msgbuf.c | 10 ++++++++--
 1 file changed, 8 insertions(+), 2 deletions(-)

diff --git a/drivers/net/wireless/broadcom/brcm80211/brcmfmac/msgbuf.c b/drivers/net/wireless/broadcom/brcm80211/brcmfmac/msgbuf.c
index 79c1891db597..260c2b535de3 100644
--- a/drivers/net/wireless/broadcom/brcm80211/brcmfmac/msgbuf.c
+++ b/drivers/net/wireless/broadcom/brcm80211/brcmfmac/msgbuf.c
@@ -534,8 +534,14 @@ static int brcmf_msgbuf_query_dcmd(struct brcmf_pub *drvr, int ifidx,
 		if (!skb)
 			return -EBADF;
 
-		memcpy(buf, skb->data, (len < msgbuf->ioctl_resp_ret_len) ?
-				       len : msgbuf->ioctl_resp_ret_len);
+		len = min(len, msgbuf->ioctl_resp_ret_len);
+		if (len > skb->len) {
+			bphy_err(drvr, "invalid ioctl resp len %u (max %u)\n",
+				 msgbuf->ioctl_resp_ret_len, skb->len);
+			brcmu_pkt_buf_free_skb(skb);
+			return -EBADF;
+		}
+		memcpy(buf, skb->data, len);
 	}
 	brcmu_pkt_buf_free_skb(skb);
 

---
base-commit: 73726e7bf8e67ff0c71e4034a23d16afb6412304
change-id: 20261222-brcmfmac-msgbuf-ioctl-resp-len-58116871dddd

Best regards,
-- 
Maoyi Xie <maoyixie.tju@gmail.com>

