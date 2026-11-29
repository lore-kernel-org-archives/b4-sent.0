From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Sun, 29 Nov 2026 11:26:31 +0400
Subject: [PATCH] Input: bma150 - Fix runtime PM usage count leak in open
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261129-s2p-c10-v1-1-a4e4c4a3cdad@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXM0QpAQBCF4VfRXNsyS4pXkQt2ZhkXaAcpeXeLy
 6/+cy5QDsIKdXJB4ENUljkC0wTc2M0DG6FosJktEW1l1K7GYWbQe6K8zKlgglivgb2c31PT/ta
 9n9ht7xzu+wFQ9nr/awAAAA==
X-Change-ID: 20261129-s2p-c10-1ffdd363d4ed
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Jonathan Cameron <jic23@cam.ac.uk>, Alan Cox <alan@linux.intel.com>, 
 Eric Andersson <eric.andersson@unixphere.com>, 
 Albert Zhang <xu.zhang@bosch-sensortec.com>
Cc: Dmitry Torokhov <dtor@mail.ru>, linux-input@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795937193; l=1766;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=Vi7cS+GwNFwFBsar/B7BF5X/Q/A2XEOwv2mxEJ1/28Q=;
 b=qeqzEv18ROj613k0hBcKD1RnBt5fndQnejlZKzYwotLHY8418YUqG8RVeuTVf3k6aZHWiZFMG
 4+zGeKyFhExAq3j8bY6wb1++ozSmNpGU5DLavU6B7xlfqkzAL/JxwHI
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

pm_runtime_get_sync() keeps the usage count raised even when it fails,
and bma150_open() returns on that error without dropping it. The same
happens when bma150_set_mode() fails. The input core does not call
close() after a failed open(), so every failed open leaks one count.

Drop the reference on both error paths.

Fixes: c17ca3f5a2c9 ("Input: add driver for Bosch Sensortec's BMA150 accelerometer")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
Found by checks derived from the spec2patch kernel API specifications,
with the help of an AI coding assistant (Claude); I reviewed the
analysis and the fix.
---
 drivers/input/misc/bma150.c | 8 ++++++--
 1 file changed, 6 insertions(+), 2 deletions(-)

diff --git a/drivers/input/misc/bma150.c b/drivers/input/misc/bma150.c
index 16aecc9b5ef4..67c0804e5b3b 100644
--- a/drivers/input/misc/bma150.c
+++ b/drivers/input/misc/bma150.c
@@ -347,8 +347,10 @@ static int bma150_open(struct input_dev *input)
 	int error;
 
 	error = pm_runtime_get_sync(&bma150->client->dev);
-	if (error < 0 && error != -ENOSYS)
+	if (error < 0 && error != -ENOSYS) {
+		pm_runtime_put_noidle(&bma150->client->dev);
 		return error;
+	}
 
 	/*
 	 * See if runtime PM woke up the device. If runtime PM
@@ -356,8 +358,10 @@ static int bma150_open(struct input_dev *input)
 	 */
 	if (bma150->mode != BMA150_MODE_NORMAL) {
 		error = bma150_set_mode(bma150, BMA150_MODE_NORMAL);
-		if (error)
+		if (error) {
+			pm_runtime_put_sync(&bma150->client->dev);
 			return error;
+		}
 	}
 
 	return 0;

---
base-commit: 25faec9ce61c01fb45abf812a222c5b43c3cd5c5
change-id: 20261129-s2p-c10-1ffdd363d4ed

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

