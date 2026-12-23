From: Weidong Wang <weidongw@illinois.edu>
Date: Wed, 23 Dec 2026 02:31:51 -0600
Subject: [PATCH v2] ipmi: ipmb: Stop the transmit thread before clearing
 client and slave
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-kbug-l2310-v2-1-369c9585d216@illinois.edu>
X-B4-Tracking: v=1; b=H4sIAPeGK2sC/22NQQ6CMBBFr0JmbU07GBBX3sOwsO0URgmYljYaw
 t0tuHX5kvffXyCQZwpwKRbwlDjwNGbAQwGmv48dCbaZASVWChHFU8dODFgqKWpjTo08U+kqCXn
 w8uT4vcdu7Y9D1A8y81bYjJ7DPPnP/pbU5v0NJyWUcLqplbNG1+SuPAw8ThyOZCO067p+AQS/p
 lW5AAAA
X-Change-ID: 20261222-kbug-l2310-7cc4908e3f60
To: Corey Minyard <corey@minyard.net>
Cc: Andrew Manley <andrew.manley@sealingtech.com>, 
 openipmi-developer@lists.sourceforge.net, linux-kernel@vger.kernel.org, 
 Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798014711; l=1855;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=XCbjJ8Az+abqNJYk89MFelJQ8bVJO2Hd/cPQ4blb5hs=;
 b=scqyJPpU99pdr3QX3gL3CBWqKKTGbN4ShyE4vcxZm7o4Gze8kHQ9tJZmOYzm9VhHZfhSlUI/o
 XCEDC2YlD1rA9oTeG1LRYg464Yk/BS/qBxY11yrHVhF0zlWQ+a2etGh
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ipmi_ipmb_cleanup() clears iidev->client before stopping the thread, so
a thread waiting for a response retries and oopses in i2c_transfer().
Stop the thread once the slave is unregistered, before the slave device
is released and the pointers are cleared.

Found by a static analysis tool.

Fixes: 63c4eb347164 ("ipmi:ipmb: Add initial support for IPMI over IPMB")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
Changes in v2:
- Stop the thread after i2c_slave_unregister() (Corey Minyard), before
  i2c_unregister_device(), since the thread reads iidev->slave->addr.
- v1: https://lore.kernel.org/all/20261222-kbug-l2310-v1-1-fb971fdcb7ef@illinois.edu/

The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/char/ipmi/ipmi_ipmb.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/char/ipmi/ipmi_ipmb.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/char/ipmi/ipmi_ipmb.c b/drivers/char/ipmi/ipmi_ipmb.c
index 0396e024c1b0..fdbc4a33eb6b 100644
--- a/drivers/char/ipmi/ipmi_ipmb.c
+++ b/drivers/char/ipmi/ipmi_ipmb.c
@@ -445,12 +445,12 @@ static void ipmi_ipmb_cleanup(struct ipmi_ipmb_dev *iidev)
 {
 	if (iidev->slave) {
 		i2c_slave_unregister(iidev->slave);
+		ipmi_ipmb_stop_thread(iidev);
 		if (iidev->slave != iidev->client)
 			i2c_unregister_device(iidev->slave);
 	}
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

