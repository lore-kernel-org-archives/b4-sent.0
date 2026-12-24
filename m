From: Weidong Wang <weidongw@illinois.edu>
Date: Wed, 23 Dec 2026 23:45:40 -0600
Subject: [PATCH v3] ipmi: ipmb: Stop the transmit thread before clearing
 client and slave
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-kbug-l2310-v3-1-00b4d006371f@illinois.edu>
X-B4-Tracking: v=1; b=H4sIAISxLGsC/22NwQ6CMBAFf8X0bE27lQKe/A/jwbZbWCVgKDQaw
 r9L8aLG4yRv5k0sYE8Y2GEzsR4jBeraBdR2w2x9aSvk5BZmIEBLAOA3M1a8ASUFz63dl6JA5bV
 gi3Dv0dNjjZ3Obw6juaIdUiEtagpD1z/XtyjT7m84Si65N2UuvbMmR3+kpqG2o7BDN7LUjvBpq
 y8bFlvp0pZZkTmQ+see5/kF5jIM6/cAAAA=
X-Change-ID: 20261222-kbug-l2310-7cc4908e3f60
To: Corey Minyard <corey@minyard.net>
Cc: Andrew Manley <andrew.manley@sealingtech.com>, 
 openipmi-developer@lists.sourceforge.net, linux-kernel@vger.kernel.org, 
 Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798091142; l=2189;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=1RoIfCaNQK1l6ti33nGLaDpvoK8Pjwmp9zaHUHLR7gI=;
 b=lbkhjCA1jTSSij44AdKFCNWtRdLOTycgz++cFRTiGL9yS8z3Dv4mNbaN9jU4ckplOwKTH6ZHf
 kWN2x2q1+hZDPH01ndGg/BJB04MXiVf5Mxuq50xCJc/Kr9mKKSZdRqr
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ipmi_ipmb_cleanup() clears iidev->client before stopping the thread, so
a thread waiting for a response retries and dereferences the NULL
client. Stop the thread once the slave is unregistered, but before the
slave device is freed, because the thread reads its address.

Found by a static analysis tool.

Fixes: 63c4eb347164 ("ipmi:ipmb: Add initial support for IPMI over IPMB")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
Changes in v3:
- Stop the thread unconditionally (Corey Minyard). It stays before
  i2c_unregister_device(): that frees the slave, and the thread reads
  iidev->slave->addr in ipmi_ipmb_format_for_xmit().
- v1: https://lore.kernel.org/all/20261222-kbug-l2310-v1-1-fb971fdcb7ef@illinois.edu/
- v2: https://lore.kernel.org/all/20261223-kbug-l2310-v2-1-369c9585d216@illinois.edu/

The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/char/ipmi/ipmi_ipmb.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/char/ipmi/ipmi_ipmb.c | 9 ++++-----
 1 file changed, 4 insertions(+), 5 deletions(-)

diff --git a/drivers/char/ipmi/ipmi_ipmb.c b/drivers/char/ipmi/ipmi_ipmb.c
index 0396e024c1b0..6e796165351d 100644
--- a/drivers/char/ipmi/ipmi_ipmb.c
+++ b/drivers/char/ipmi/ipmi_ipmb.c
@@ -443,14 +443,13 @@ static void ipmi_ipmb_request_events(void *send_info)
 
 static void ipmi_ipmb_cleanup(struct ipmi_ipmb_dev *iidev)
 {
-	if (iidev->slave) {
+	if (iidev->slave)
 		i2c_slave_unregister(iidev->slave);
-		if (iidev->slave != iidev->client)
-			i2c_unregister_device(iidev->slave);
-	}
+	ipmi_ipmb_stop_thread(iidev);
+	if (iidev->slave && iidev->slave != iidev->client)
+		i2c_unregister_device(iidev->slave);
 	iidev->slave = NULL;
 	iidev->client = NULL;
-	ipmi_ipmb_stop_thread(iidev);
 }
 
 static void ipmi_ipmb_remove(struct i2c_client *client)

---
base-commit: fa24f871aa15441dc509b2642318b82d7f5bbf0d
change-id: 20261222-kbug-l2310-7cc4908e3f60

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

