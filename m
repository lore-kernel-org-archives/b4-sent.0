From: Weidong Wang <weidongw@illinois.edu>
Date: Tue, 22 Dec 2026 17:28:26 -0600
Subject: [PATCH] ipmi: ipmb: Stop the transmit thread before clearing
 client and slave
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-kbug-l2310-v1-1-fb971fdcb7ef@illinois.edu>
X-B4-Tracking: v=1; b=H4sIAJkHK2sC/yXMTQ5AMBBA4avIrDVpp+LvKmJBDQZBWkQi7q5Yf
 ov3LnBkmRzkwQWWDna8zB4qDMD01dyR4MYbUGKsEFGM9d6JCbWSIjEmymRKuo0l+GC11PL5zYr
 yt9vrgcz2HuC+H9YhH+duAAAA
X-Change-ID: 20261222-kbug-l2310-7cc4908e3f60
To: Corey Minyard <corey@minyard.net>
Cc: Andrew Manley <andrew.manley@sealingtech.com>, 
 openipmi-developer@lists.sourceforge.net, linux-kernel@vger.kernel.org, 
 Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797982106; l=1758;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=ZIXC6I/R6cK9i2Jg3oBjQQ7o5Aqj9sNHr1Z9LlBbbHs=;
 b=k6fTT3Go57HZQUe8G4NcdjlNL1xNTJsRCYnD6Lz0dfvzgAfwZq4iQ8vG31galJ0ZwCB8DzOom
 1vDIjvztDq8AKOlg2hARY+xQx66a0lhJaLB0geRT6uEgzfL0mJ45YVW
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ipmi_ipmb_cleanup() sets iidev->client and iidev->slave to NULL before
stopping the transmit thread. If a command is waiting for its response,
the wakeup from ipmi_ipmb_stop_thread() makes the thread retry the
send, and i2c_transfer(iidev->client->adapter, ...) oopses on the NULL
client. Stop the thread first.

Found by a static analysis tool.

Fixes: 63c4eb347164 ("ipmi:ipmb: Add initial support for IPMI over IPMB")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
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
index 0396e024c1b0..96a30037375b 100644
--- a/drivers/char/ipmi/ipmi_ipmb.c
+++ b/drivers/char/ipmi/ipmi_ipmb.c
@@ -443,6 +443,7 @@ static void ipmi_ipmb_request_events(void *send_info)
 
 static void ipmi_ipmb_cleanup(struct ipmi_ipmb_dev *iidev)
 {
+	ipmi_ipmb_stop_thread(iidev);
 	if (iidev->slave) {
 		i2c_slave_unregister(iidev->slave);
 		if (iidev->slave != iidev->client)
@@ -450,7 +451,6 @@ static void ipmi_ipmb_cleanup(struct ipmi_ipmb_dev *iidev)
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

