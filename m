From: Weidong Wang <weidongw@illinois.edu>
Date: Wed, 23 Dec 2026 12:15:10 -0600
Subject: [PATCH 1/2] fbdev: au1100fb: Fix off-by-one in setcolreg palette
 check
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-kbug-l3937-v1-1-2e213ff2821f@illinois.edu>
References: <20261223-kbug-l3937-v1-0-2e213ff2821f@illinois.edu>
In-Reply-To: <20261223-kbug-l3937-v1-0-2e213ff2821f@illinois.edu>
To: Helge Deller <deller@gmx.de>
Cc: linux-fbdev@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798049712; l=980;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=Qwi26HR8KVZR01/4/wlaNzdBJCRjKebbdm5HUkR3u6o=;
 b=NJTOKd33ap4tM+V/udz9bv4NYJkQGcrER0vsLQlh27VyFtc+PC2RfZHaWwqdaPOEjDmcOc3vr
 uXsGBixb9jfBzsAKrBx4JU4YOjYBk6D2NCWyAx3AqHEHSChkzwGMPmy
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In truecolor mode au1100fb_fb_setcolreg() rejects only regno > 16, but
the pseudo palette has 16 entries. An FBIOPUTCMAP ioctl that sets color
register 16 writes one u32 past the end of the palette. Reject
regno >= 16.

Found by a static analysis tool.

Fixes: 3b495f2bb749 ("Au1100 FB driver uplift for 2.6.")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
 drivers/video/fbdev/au1100fb.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/video/fbdev/au1100fb.c b/drivers/video/fbdev/au1100fb.c
index 1b29542aa69d..c5ae86fa5066 100644
--- a/drivers/video/fbdev/au1100fb.c
+++ b/drivers/video/fbdev/au1100fb.c
@@ -568,7 +568,7 @@ static int au1100fb_fb_setcolreg(unsigned regno, unsigned red, unsigned green, u
 
 	if (fbi->fix.visual == FB_VISUAL_TRUECOLOR) {
 		/* Place color in the pseudopalette */
-		if (regno > 16)
+		if (regno >= 16)
 			return -EINVAL;
 
 		palette = (u32*)fbi->pseudo_palette;

-- 
2.56.1

