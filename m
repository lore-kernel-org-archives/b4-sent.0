From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Sun, 29 Nov 2026 11:26:36 +0400
Subject: [PATCH] usb: xhci: Fix runtime PM usage count leak in port
 bandwidth debugfs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261129-s2p-c11-v1-1-104ac0679b2d@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMyw5AQAyF4VeRrk2ilbi9iliMUdQCmSIS8e4Gy
 y/5z7lA2QsrVNEFng9RWeYAjCNwo50HNtIFAyWUIVJplFbjEA2XOdk0LbhwLYR69dzL+T3VzW/
 d24nd9s7hvh9FOeWPawAAAA==
X-Change-ID: 20261129-s2p-c11-e972a338e8cb
To: Mathias Nyman <mathias.nyman@intel.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Xu Rao <raoxu@uniontech.com>
Cc: Mathias Nyman <mathias.nyman@linux.intel.com>, 
 linux-usb@vger.kernel.org, Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795937199; l=1345;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=W+VlnwoUCWZAv2ef/sNoxKTmzwwG+ivkQWqT4WXTC2c=;
 b=c3I60rK5jCxBEJ4M9vdLTE/MWDhMON9SGvQVCgTU15HTR+HnS8nAmdOCMq/4fULJ9FcKN43bG
 v3Sei1B8S56Aj7uuoRmmprCvJoGm67hRKaJBLSPlB2ZYq0XqYmedvyo
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

xhci_port_bw_show() returns when pm_runtime_get_sync() fails without
dropping the usage count that pm_runtime_get_sync() always takes, so
each failed read of the debugfs file leaks one count.

Use pm_runtime_resume_and_get(), which drops the count on failure.

Fixes: 59d50e53e070 ("usb: xhci: Add debugfs support for xHCI port bandwidth")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
Found by checks derived from the spec2patch kernel API specifications,
with the help of an AI coding assistant (Claude); I reviewed the
analysis and the fix.
---
 drivers/usb/host/xhci-debugfs.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/usb/host/xhci-debugfs.c b/drivers/usb/host/xhci-debugfs.c
index 2aa01d99f23d..1fe8387882f6 100644
--- a/drivers/usb/host/xhci-debugfs.c
+++ b/drivers/usb/host/xhci-debugfs.c
@@ -679,7 +679,7 @@ static int xhci_port_bw_show(struct xhci_hcd *xhci, u8 dev_speed,
 	struct usb_hcd			*hcd = xhci_to_hcd(xhci);
 	struct device			*dev = hcd->self.controller;
 
-	ret = pm_runtime_get_sync(dev);
+	ret = pm_runtime_resume_and_get(dev);
 	if (ret < 0)
 		return ret;
 

---
base-commit: 25faec9ce61c01fb45abf812a222c5b43c3cd5c5
change-id: 20261129-s2p-c11-e972a338e8cb

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

