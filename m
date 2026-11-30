From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 02:29:00 +0400
Subject: [PATCH v2] Input: bma150 - Fix runtime PM usage count leak in open
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-c10-v2-1-7345a0bb3aff@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/2WNQQ6CMBBFr0JmbQlTGhJdeQ/DYugMMiYCaaFRC
 XcXcOnyJe+/v0CUoBLhki0QJGnUod/AnjLwHfV3Mcobgy1shWjPJtrReCwMti1zWZXshGGzxyC
 tvo7Srf5xnJuH+Gmf70ancRrC+7hKuHv/1YQGDTlx3lHpmfj6bD4zaU4+J4F6XdcvckF3QrMAA
 AA=
X-Change-ID: 20261129-s2p-c10-1ffdd363d4ed
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>
Cc: linux-input@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796077741; l=2005;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=I4ByVt07Q7MvQmaYYztUEYmZi/zG/D5pagnJYwXBHfE=;
 b=EZ2mXsSrbHPFoL2Q+dVDJ5gd+G1EHsrf04eZdk7fvuQnP2igpZA8Fu0sgKGqfP10FVLkayq1C
 TC4kRRzlgXtBoD48GFPekmc+KJGpDEf3s3EnXTn3K7mI0/NB3pRZD9d
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

pm_runtime_get_sync() keeps the usage count raised even when it fails,
and bma150_open() returns on that error without dropping it. The same
happens when bma150_set_mode() fails. The input core does not call
close() after a failed open(), so every failed open leaks one count.

Use pm_runtime_resume_and_get(), which drops the count when it fails,
and put the reference when setting the mode fails.

Fixes: c17ca3f5a2c9 ("Input: add driver for Bosch Sensortec's BMA150 accelerometer")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
Found by checks derived from the spec2patch kernel API specifications,
with the help of an AI coding assistant (Claude); I reviewed the
analysis and the fix.
---
Changes in v2:
- Use pm_runtime_resume_and_get() and a plain pm_runtime_put() (Dmitry).
- Link to v1: https://patch.msgid.link/20261129-s2p-c10-v1-1-a4e4c4a3cdad@mbzuai.ac.ae
---
 drivers/input/misc/bma150.c | 8 +++++---
 1 file changed, 5 insertions(+), 3 deletions(-)

diff --git a/drivers/input/misc/bma150.c b/drivers/input/misc/bma150.c
index 16aecc9b5ef4..c14ce8862697 100644
--- a/drivers/input/misc/bma150.c
+++ b/drivers/input/misc/bma150.c
@@ -346,8 +346,8 @@ static int bma150_open(struct input_dev *input)
 	struct bma150_data *bma150 = input_get_drvdata(input);
 	int error;
 
-	error = pm_runtime_get_sync(&bma150->client->dev);
-	if (error < 0 && error != -ENOSYS)
+	error = pm_runtime_resume_and_get(&bma150->client->dev);
+	if (error)
 		return error;
 
 	/*
@@ -356,8 +356,10 @@ static int bma150_open(struct input_dev *input)
 	 */
 	if (bma150->mode != BMA150_MODE_NORMAL) {
 		error = bma150_set_mode(bma150, BMA150_MODE_NORMAL);
-		if (error)
+		if (error) {
+			pm_runtime_put(&bma150->client->dev);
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

