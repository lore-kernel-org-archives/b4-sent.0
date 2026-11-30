From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 02:55:38 +0400
Subject: [PATCH] media: i2c: alvium-csi2: Fix runtime PM put after failed
 resume
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-c05-v1-1-1748d4115378@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDQyNL3WKjAt1kA1NdQ8Mko8S0lMQUIxNjJaDqgqLUtMwKsEnRsRB+cWl
 SVmpyCUi7Um0tAC/OfTFrAAAA
X-Change-ID: 20261129-s2p-c05-11b2afdad243
To: Tommaso Merciai <tomm.merciai@gmail.com>, 
 Martin Hecht <mhecht73@gmail.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Hans Verkuil <hverkuil@kernel.org>
Cc: linux-media@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796079339; l=1503;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=GjhbnbuHmoWymt+rxTSlJK6tfWM2ZuHYH3q3QXAD66Y=;
 b=ruL+2VeZu1egF/p//wnsQYCxqIYRampCRUCuPJ0XeUN84zFGPoC+kRLSHNNuIVYUkfmVGfFfr
 2wsKOV7zHEcCc9bRGSfBXRDbMInPOBr04Cg7raYSiyW4AUCN1i9kngo
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When pm_runtime_resume_and_get() fails in alvium_s_stream(), the code
jumps to the out label, which calls pm_runtime_put(). The usage count
was not taken, so it would be dropped once more than it was raised.

The path is not reachable today, because probe never drops its runtime
PM reference and the resume cannot fail. Fix it so that the error path
is correct on its own.

Unlock the state and return the error directly in that case.

Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
Found by checks derived from the spec2patch kernel API specifications,
with the help of an AI coding assistant (Claude); I reviewed the
analysis and the fix.
---
 drivers/media/i2c/alvium-csi2.c | 6 ++++--
 1 file changed, 4 insertions(+), 2 deletions(-)

diff --git a/drivers/media/i2c/alvium-csi2.c b/drivers/media/i2c/alvium-csi2.c
index 1fc8c5e8c86b..0afa171456ab 100644
--- a/drivers/media/i2c/alvium-csi2.c
+++ b/drivers/media/i2c/alvium-csi2.c
@@ -1819,8 +1819,10 @@ static int alvium_s_stream(struct v4l2_subdev *sd, int enable)
 
 	if (enable) {
 		ret = pm_runtime_resume_and_get(&client->dev);
-		if (ret < 0)
-			goto out;
+		if (ret < 0) {
+			v4l2_subdev_unlock_state(state);
+			return ret;
+		}
 
 		ret = __v4l2_ctrl_handler_setup(&alvium->ctrls.handler);
 		if (ret)

---
base-commit: 25faec9ce61c01fb45abf812a222c5b43c3cd5c5
change-id: 20261129-s2p-c05-11b2afdad243

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

