From: Minase Ray <nemu1.2500.o.o@gmail.com>
Date: Tue, 15 Dec 2026 21:48:12 +0900
Subject: [PATCH] media: i2c: s5kjn1: Fix crop height returned by
 get_selection
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-s5kjn1-crop-height-v1-1-74fe4a391b8e@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQrCQAxG4auUrA2YkSnWq4iLGn87qTAtkypC6
 d0ddfkt3lvJUQxOp2algpe5TblCdg1p6vMAtls1hX1oJUhkj48xC2uZZk6wIS3cxaNop+0BPai
 Gc8Hd3r/p+fK3P68jdPmeaNs+PWJ64nYAAAA=
X-Change-ID: 20261215-s5kjn1-crop-height-9581c9c63eae
To: Vladimir Zapolskiy <vladimir.zapolskiy@linaro.org>, 
 Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: linux-media@vger.kernel.org, stable@vger.kernel.org, 
 Minase Ray <nemu1.2500.o.o@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797338891; l=1199;
 i=nemu1.2500.o.o@gmail.com; s=20261215; h=from:subject:message-id;
 bh=c3swBCrGSD7xSi6nbot88NyRJbpZaGuTdbD50Vueh1A=;
 b=zat5w1MYAKBfhLBizm3XiTwe0HT/41Gw16KSJpYzOmV1LaSMVpHc0/LFyiuOtqsTEmZMyloIK
 3hyG3wh88XVC145GDGWxMJc3KVNayWvPfQvUCfZnGXnIZMv2yDSijE0
X-Developer-Key: i=nemu1.2500.o.o@gmail.com; a=ed25519;
 pk=9wd0CUTSeF6wZ8XfZxKudI3ko8o+Fe2XFmlv3pc3Q4M=
X-Endpoint-Received: by B4 Relay for nemu1.2500.o.o@gmail.com/20261215 with auth_id=1884
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

s5kjn1_get_selection() assigns the mode width to the height of the
rectangle, so userspace gets a wrong height for both the crop rectangle
and the crop bounds.

Return the mode height instead.

Found by code inspection with the help of Claude Code, which also
drafted the fix and this message.

Fixes: e38fd0933c75 ("media: i2c: add Samsung S5KJN1 image sensor device driver")
Cc: stable@vger.kernel.org
Signed-off-by: Minase Ray <nemu1.2500.o.o@gmail.com>
---
 drivers/media/i2c/s5kjn1.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/media/i2c/s5kjn1.c b/drivers/media/i2c/s5kjn1.c
index 3b4d05257..de2b3a039 100644
--- a/drivers/media/i2c/s5kjn1.c
+++ b/drivers/media/i2c/s5kjn1.c
@@ -1081,7 +1081,7 @@ static int s5kjn1_get_selection(struct v4l2_subdev *sd,
 		sel->r.left = 0;
 		sel->r.top = 0;
 		sel->r.width = s5kjn1->mode->width;
-		sel->r.height = s5kjn1->mode->width;
+		sel->r.height = s5kjn1->mode->height;
 		return 0;
 	default:
 		return -EINVAL;

---
base-commit: 18bc3012f24ca15c0650f707cbaf55e49d3d64f8
change-id: 20261215-s5kjn1-crop-height-9581c9c63eae

Best regards,
--  
Minase Ray <nemu1.2500.o.o@gmail.com>

