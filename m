From: Minase Ray <nemu1.2500.o.o@gmail.com>
Date: Tue, 15 Dec 2026 21:48:10 +0900
Subject: [PATCH] media: i2c: s5k3m5: Fix crop height returned by
 get_selection
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-s5k3m5-crop-height-v1-1-14caaeec6914@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQrCMBCF4auUWTuQjEbEq4iLJh2bsTQtmShCy
 d0bdfnxeP8GyllY4dptkPktKktqsIcOQuzTyChDM5ChsyXrUN10nB2GvKwYWcZY8OJObTTkjbH
 Qjmvmh3x+0dv9b335J4fyLUGtO1Ilz4Z2AAAA
X-Change-ID: 20261215-s5k3m5-crop-height-85426102b001
To: Vladimir Zapolskiy <vladimir.zapolskiy@linaro.org>, 
 Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: linux-media@vger.kernel.org, stable@vger.kernel.org, 
 Minase Ray <nemu1.2500.o.o@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797338889; l=1198;
 i=nemu1.2500.o.o@gmail.com; s=20261215; h=from:subject:message-id;
 bh=gxC5h2SX3KJP2otdzQdxKSgywQuBsECEKknP8DwFV30=;
 b=GQwSUOYAwJbDJCNnALs4TQTHQKqUs5anEgWV7UezcVSBbVvgKlOv2Rfm7RlLr4TZyjy3fBPZJ
 CWp5JtK9l38CXGIDny+7Lo0RM6r/5cO4Nsg8Z3uOkT3PbHeLsT/GTwG
X-Developer-Key: i=nemu1.2500.o.o@gmail.com; a=ed25519;
 pk=9wd0CUTSeF6wZ8XfZxKudI3ko8o+Fe2XFmlv3pc3Q4M=
X-Endpoint-Received: by B4 Relay for nemu1.2500.o.o@gmail.com/20261215 with auth_id=1884
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

s5k3m5_get_selection() assigns the mode width to the height of the
rectangle, so userspace gets a wrong height for both the crop rectangle
and the crop bounds.

Return the mode height instead.

Found by code inspection with the help of Claude Code, which also
drafted the fix and this message.

Fixes: 7d402666094c ("media: i2c: Add Samsung S5K3M5 13MP camera sensor driver")
Cc: stable@vger.kernel.org
Signed-off-by: Minase Ray <nemu1.2500.o.o@gmail.com>
---
 drivers/media/i2c/s5k3m5.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/media/i2c/s5k3m5.c b/drivers/media/i2c/s5k3m5.c
index eb08a386c..9f4348a66 100644
--- a/drivers/media/i2c/s5k3m5.c
+++ b/drivers/media/i2c/s5k3m5.c
@@ -1054,7 +1054,7 @@ static int s5k3m5_get_selection(struct v4l2_subdev *sd,
 		sel->r.left = 0;
 		sel->r.top = 0;
 		sel->r.width = s5k3m5->mode->width;
-		sel->r.height = s5k3m5->mode->width;
+		sel->r.height = s5k3m5->mode->height;
 		return 0;
 	default:
 		return -EINVAL;

---
base-commit: 18bc3012f24ca15c0650f707cbaf55e49d3d64f8
change-id: 20261215-s5k3m5-crop-height-85426102b001

Best regards,
--  
Minase Ray <nemu1.2500.o.o@gmail.com>

