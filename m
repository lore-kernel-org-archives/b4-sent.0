From: Stephan Botes <stephanbotesIT@proton.me>
Date: Thu, 24 Dec 2026 00:31:40 +0200
Subject: [PATCH v2] usb: core: config: use corrected values for
 wBytesPerInterval limit
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-b4-usb-config-wbytes-v2-1-511149e025f7@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMMQ6DMAxA0atEnmsJrMDQq1QMJDjgDqGKSaFC3
 L0Bxjf8v4NyElZ4mh0Sf0VljgX0MOCnPo6MMhQDVdTWRBadxawO/RyDjLi638KKPti6b9mGphq
 gpJ/EQbZr++pua3Zv9sv5guP4A+dXdo54AAAA
X-Change-ID: 20261224-b4-usb-config-wbytes-cf41a6e4f50d
To: Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: linux-usb@vger.kernel.org, Stephan Botes <stephanbotesIT@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798065147; l=3024;
 i=stephanbotesIT@proton.me; s=20261224; h=from:subject:message-id;
 bh=lh6Od0RxAju0g1x6+FJwQVhKekh+leEU4PgWhiivLSA=;
 b=Y1UHkHxp560Q96dw/yB56lKdWExrhVoi9CYdJH21Ne/zEnfkfz5tiejk4EXw9Uow2SZpjl5W/
 hM1iz3sZcKEBooGU7ADhUoLGkmZr8VbcT1w+veYIdjQrKfhr67jgcYH
X-Developer-Key: i=stephanbotesIT@proton.me; a=ed25519;
 pk=XUek6CHQQaU78CegTfAWR3nrH3ed61JxgQCLVIR+7qE=
X-Endpoint-Received: by B4 Relay for stephanbotesIT@proton.me/20261224 with auth_id=1984
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

usb_parse_ss_endpoint_companion() stores corrected bMaxBurst and
bmAttributes values in ep->ss_ep_comp when a device reports values that
are out of range, but then calculates the wBytesPerInterval limit from
the raw descriptor. The limit can therefore be larger than what the
endpoint is able to transfer, and an excessive wBytesPerInterval is
accepted.

On interrupt IN endpoints, where a wBytesPerInterval smaller than
wMaxPacketSize is replaced by the limit, the result can also be zero:
with wMaxPacketSize = 1024 and bMaxBurst = 63 the limit is 65536, which
is truncated to 0 by cpu_to_le16().

desc used to point to the stored copy of the descriptor, so the
corrected values were used. This was lost when the
usb_host_ss_ep_comp structure was removed. Calculate the limit from
ep->ss_ep_comp again. Nothing changes for descriptors whose values are
in range.

The problem was found by static review with Antigravity, an AI coding
assistant. The fix and this changelog were revised with Claude Opus 5.6.

Fixes: 842f16905dfc ("USB: remove the usb_host_ss_ep_comp structure")
Signed-off-by: Stephan Botes <stephanbotesIT@proton.me>
---
The old and new versions of the function were tested in a userspace
harness with ASan and UBSan. The new version no longer gives 0
in the case described in the changelog, and results are the same for all
in-range descriptors tried. drivers/usb/core/ in usb-next builds without
warnings (x86_64 defconfig, gcc 16, W=1). Not tested on hardware.
---
Changes in v2:
- Send as a proper patch email.
- Drop patches 1/3 and 2/3. Patch 1/3 did not change which descriptors
  are rejected. Patch 2/3 claimed a zero bLength could stall the eUSB2
  loop, but usb_parse_configuration() already rules that out.
- Drop the U16_MAX clamps, which had no effect.
- Correct the description and add a Fixes tag.
- Link to v1: https://lore.kernel.org/r/_tQCVIlaUKxO7vj87uyr9xSpUc1glwDccBxoAMfidnhCMCwAIPPLRLJlWF-uT0dy77z3CEpFVzQ7woBTwI60BInCX4KvdMmwYWZCntofo2s=@proton.me
---
 drivers/usb/core/config.c | 6 +++---
 1 file changed, 3 insertions(+), 3 deletions(-)

diff --git a/drivers/usb/core/config.c b/drivers/usb/core/config.c
index 0e79b7f8a..2f031ea6a 100644
--- a/drivers/usb/core/config.c
+++ b/drivers/usb/core/config.c
@@ -170,12 +170,12 @@ static void usb_parse_ss_endpoint_companion(struct device *ddev, int cfgno,
 	}
 
 	if (usb_endpoint_xfer_isoc(&ep->desc))
-		max_tx = (desc->bMaxBurst + 1) *
-			(USB_SS_MULT(desc->bmAttributes)) *
+		max_tx = (ep->ss_ep_comp.bMaxBurst + 1) *
+			(USB_SS_MULT(ep->ss_ep_comp.bmAttributes)) *
 			usb_endpoint_maxp(&ep->desc);
 	else if (usb_endpoint_xfer_int(&ep->desc))
 		max_tx = usb_endpoint_maxp(&ep->desc) *
-			(desc->bMaxBurst + 1);
+			(ep->ss_ep_comp.bMaxBurst + 1);
 	else
 		max_tx = 999999;
 	/*

---
base-commit: 190437dbf86ed6ae20b8d57d45f9c559c49abfe9
change-id: 20261224-b4-usb-config-wbytes-cf41a6e4f50d

Best regards,
--  
Stephan Botes <stephanbotesIT@proton.me>

