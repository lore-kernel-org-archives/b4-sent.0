From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 02:55:52 +0400
Subject: [PATCH] media: i2c: ar0521: Fix runtime PM leak on early stream
 start errors
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-c22-v1-1-368eb5f7228d@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDQyNL3WKjAt1kIyNdMwOjxLREI0NjEyNTJaDqgqLUtMwKsEnRsRB+cWl
 SVmpyCUi7Um0tAOch25xrAAAA
X-Change-ID: 20261129-s2p-c22-602afa213425
To: Sakari Ailus <sakari.ailus@linux.intel.com>, 
 =?utf-8?q?Krzysztof_Ha=C5=82asa?= <khalasa@piap.pl>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: linux-media@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796079354; l=1385;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=QwBjqdZtMBV623EHy1HoolWplTi/0NpLoTN9s8ISUik=;
 b=SRTkL49+loRmVMW+YzW3ElqKe7QvtKTkI6rs5oLmLl/ueChcPS5ZiRTCKrS/TJm5ivMdUEvIO
 BGWLdBdD88PCuQXMbd9M3KFqlahdlR/S0BQ46RT2Qb+oC9I9LcaJPqP
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ar0521_set_stream() returns directly when the first reset write or
ar0521_set_geometry() fails, after pm_runtime_resume_and_get() has
taken a reference. The later errors already go to the err label, which
drops it.

Use the err label for these two errors as well.

Fixes: e0b8d21b6256 ("media: ar0521: Rework startup sequence")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
Found by checks derived from the spec2patch kernel API specifications,
with the help of an AI coding assistant (Claude); I reviewed the
analysis and the fix.
---
 drivers/media/i2c/ar0521.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/drivers/media/i2c/ar0521.c b/drivers/media/i2c/ar0521.c
index 732a9a2589fe..95bc8386901d 100644
--- a/drivers/media/i2c/ar0521.c
+++ b/drivers/media/i2c/ar0521.c
@@ -369,11 +369,11 @@ static int ar0521_set_stream(struct ar0521_dev *sensor, bool on)
 		ret = ar0521_write_reg(sensor, AR0521_REG_RESET,
 				       AR0521_REG_RESET_DEFAULTS);
 		if (ret)
-			return ret;
+			goto err;
 
 		ret = ar0521_set_geometry(sensor);
 		if (ret)
-			return ret;
+			goto err;
 
 		ret = ar0521_pll_config(sensor);
 		if (ret)

---
base-commit: 25faec9ce61c01fb45abf812a222c5b43c3cd5c5
change-id: 20261129-s2p-c22-602afa213425

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

