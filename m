From: Shahak Morag <smorag@akamai.com>
Date: Wed, 30 Dec 2026 11:24:13 +0200
Subject: [PATCH] fbcon: fix growing the consoles from another console than
 the first
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-p-32-v1-1-64799f558a57@akamai.com>
X-B4-Tracking: v=1; b=H4sIALzNNGsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDI2MD3QJdYyNdQ0MDEzMLi2RL8zRzJaDSgqLUtMwKsDHRsRB+cWlSVmp
 yCUivUm0tAAdGBRRoAAAA
X-Change-ID: 20261230-p-32-1104688c97f7
To: Helge Deller <deller@gmx.de>, Thomas Zimmermann <tzimmermann@suse.de>, 
 Simona Vetter <simona@ffwll.ch>, Arad Cohen <arcohen@akamai.com>
Cc: dri-devel@lists.freedesktop.org, linux-fbdev@vger.kernel.org, 
 stable@vger.kernel.org, Shahak Morag <smorag@akamai.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798622652; l=5127;
 i=smorag@akamai.com; s=20261228; h=from:subject:message-id;
 bh=EW+pgaKC3OrzlQBh7al+h3L+TxWaUKFCmdcP5G1TU3w=;
 b=ds0/NRN9jVLaKRnDJJAeHv63cKq4BEh90fyZ4nwLeYCk6KLN66PRRQ0x1I0nRcX4MOn5Ftonn
 bBoDbbkUhwsA+EeEj6RLqtp3Xb4ovJj8WcQ08UpjD7xZkBXnVPtQVgq
X-Developer-Key: i=smorag@akamai.com; a=ed25519;
 pk=q1prGq9QL1BKPmff6tqQEAiGPqJMbq6axbIXMryVotQ=
X-Endpoint-Received: by B4 Relay for smorag@akamai.com/20261228 with auth_id=2027
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit 325077081703 ("fbcon: do not grow the text grid beyond the active
video mode") rejects a grid that does not fit in the active mode.
VT_RESIZE and VT_RESIZEX resize all consoles and stop at the first
error. If another console than the first one is visible, a hidden
console comes first. Its new grid does not fit in the old mode, so the
ioctl now fails with -EINVAL before the mode is changed.

Before that commit the ioctl worked, but the hidden console remembered
the old mode, and switching to it set the old mode again with a grid
that was too large for it.

Ask the driver for the new mode with FB_ACTIVATE_TEST before anything is
changed, and reject the resize if the driver refuses the mode or if the
grid does not fit in what the driver makes of it. Let a hidden console
remember the new mode, which fbcon_switch() then sets when the console
gets visible. For a hidden console also use its own rotation and not the
one of the visible console. A visible console is still checked against
the mode that is really set.

The regression was found by the Sashiko review of that commit. This fix
was written with AI assistance.

Fixes: 325077081703 ("fbcon: do not grow the text grid beyond the active video mode")
Cc: stable@vger.kernel.org
Co-developed-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Shahak Morag <smorag@akamai.com>
---
Tested on linux-next 20261221 (x86_64, KASAN, QEMU/KVM) with vfb, not
rotated and rotated by 90 degrees: VT_RESIZE from tty2 to a larger mode
works again, tty1 and tty2 both get the new mode, a grid that is too
large is refused, and the out-of-bounds write that the first commit
fixes does not come back. Not tested on real hardware.

Helge, this is on top of your for-next branch. If you prefer to drop
325077081703, I can send both as one patch.
---
 drivers/video/fbdev/core/fbcon.c | 41 +++++++++++++++++++++++++---------------
 1 file changed, 26 insertions(+), 15 deletions(-)

diff --git a/drivers/video/fbdev/core/fbcon.c b/drivers/video/fbdev/core/fbcon.c
index 1597394af5c8..fa4c49a680ec 100644
--- a/drivers/video/fbdev/core/fbcon.c
+++ b/drivers/video/fbdev/core/fbcon.c
@@ -2114,6 +2114,8 @@ static int fbcon_resize(struct vc_data *vc, unsigned int width,
 	struct fbcon_display *p = &fb_display[vc->vc_num];
 	struct fb_var_screeninfo var = info->var;
 	int x_diff, y_diff, virt_w, virt_h, virt_fw, virt_fh;
+	bool visible = con_is_visible(vc);
+	int rotate = visible ? par->rotate : fbcon_display_rotation(info, p);
 
 	if (font_data_size(p->fontdata)) {
 		unsigned int size = vc_font_size(&vc->vc_font);
@@ -2129,10 +2131,10 @@ static int fbcon_resize(struct vc_data *vc, unsigned int width,
 			return -EINVAL;
 	}
 
-	virt_w = FBCON_SWAP(par->rotate, width, height);
-	virt_h = FBCON_SWAP(par->rotate, height, width);
-	virt_fw = FBCON_SWAP(par->rotate, vc->vc_font.width, vc->vc_font.height);
-	virt_fh = FBCON_SWAP(par->rotate, vc->vc_font.height, vc->vc_font.width);
+	virt_w = FBCON_SWAP(rotate, width, height);
+	virt_h = FBCON_SWAP(rotate, height, width);
+	virt_fw = FBCON_SWAP(rotate, vc->vc_font.width, vc->vc_font.height);
+	virt_fh = FBCON_SWAP(rotate, vc->vc_font.height, vc->vc_font.width);
 	var.xres = virt_w * virt_fw;
 	var.yres = virt_h * virt_fh;
 	x_diff = info->var.xres - var.xres;
@@ -2151,22 +2153,31 @@ static int fbcon_resize(struct vc_data *vc, unsigned int width,
 		if (virt_w > var.xres/virt_fw || virt_h > var.yres/virt_fh)
 			return -EINVAL;
 
+		/*
+		 * The drawing helpers do not clip, so the text grid must never
+		 * outgrow the mode it is shown in. Ask the driver for the mode
+		 * before anything is changed; it can refuse or shrink it.
+		 */
+		var.activate = FB_ACTIVATE_TEST;
+		if (fb_set_var(info, &var) ||
+		    virt_w > var.xres / virt_fw || virt_h > var.yres / virt_fh)
+			return -EINVAL;
+
 		pr_debug("resize now %ix%i\n", var.xres, var.yres);
-		if (con_is_visible(vc) && vc->vc_mode == KD_TEXT) {
+		if (visible && vc->vc_mode == KD_TEXT) {
 			var.activate = FB_ACTIVATE_NOW |
 				FB_ACTIVATE_FORCE;
 			fb_set_var(info, &var);
 		}
-		/*
-		 * The mode is only changed for a visible text console, and
-		 * fb_set_var() may fail. Never let the text grid outgrow the
-		 * mode that is actually set: the putcs/clear/bmove helpers
-		 * (in particular the rotated ones) do not clip to it.
-		 */
-		if (virt_w > info->var.xres / virt_fw ||
-		    virt_h > info->var.yres / virt_fh)
-			return -EINVAL;
-		var_to_display(p, &info->var, info);
+		if (visible) {
+			if (virt_w > info->var.xres / virt_fw ||
+			    virt_h > info->var.yres / virt_fh)
+				return -EINVAL;
+			var_to_display(p, &info->var, info);
+		} else {
+			/* fbcon_switch() sets this mode when vc gets visible */
+			var_to_display(p, &var, info);
+		}
 		par->var = info->var;
 	}
 	updatescrollmode(p, info, vc);

---
base-commit: 128c08f95455e47b13e11a5535530b3fd99339d2
change-id: 20261230-p-32-1104688c97f7

Best regards,
--  
Shahak Morag <smorag@akamai.com>

