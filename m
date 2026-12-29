From: Shahak Morag <smorag@akamai.com>
Date: Tue, 29 Dec 2026 14:49:23 +0200
Subject: [PATCH] fbcon: do not grow the text grid beyond the active video
 mode
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-p-25-v1-1-9be547153b10@akamai.com>
X-B4-Tracking: v=1; b=H4sIAFKsM2sC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIyML3QJdI1NdsxRL4yQjU7O0FNM0JaDSgqLUtMwKsDHRsRB+cWlSVmp
 yCUivUm0tAAnYcndoAAAA
X-Change-ID: 20261228-p-25-6d93b256fd5f
To: Helge Deller <deller@gmx.de>, Thomas Zimmermann <tzimmermann@suse.de>, 
 Simona Vetter <simona@ffwll.ch>
Cc: dri-devel@lists.freedesktop.org, linux-fbdev@vger.kernel.org, 
 Arad Cohen <arcohen@akamai.com>, stable@vger.kernel.org, 
 Shahak Morag <smorag@akamai.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798548562; l=2154;
 i=smorag@akamai.com; s=20261228; h=from:subject:message-id;
 bh=gcti6Lz4KrvnIWJn6nIeBePwv/mKQ8fXSAigoTufPgI=;
 b=iuF/cG8GTuuLqVGoyUE02j2EpVfZeyLUSkItWIHH8GhpyQujOqR+Gl6OAbwXuKV+qfKgA7zq9
 jFPfNxuRFP6D7nPkhN/HaH6GIFaglp6mf2mrilwAHSnTVeseGWAycuw
X-Developer-Key: i=smorag@akamai.com; a=ed25519;
 pk=q1prGq9QL1BKPmff6tqQEAiGPqJMbq6axbIXMryVotQ=
X-Endpoint-Received: by B4 Relay for smorag@akamai.com/20261228 with auth_id=2027
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

fbcon_resize() accepts a console size if some mode in info->modelist
can hold it, but it only switches to that mode for a visible KD_TEXT
console and ignores the return value of fb_set_var(). Otherwise the
grid is resized while the active mode stays smaller.

bit_putcs() clips to the screen, but the rotated renderers
cw_putcs(), ud_putcs() and ccw_putcs() do not, so on a rotated
console text is drawn past the end of the framebuffer memory.

After the optional mode switch, refuse a grid that does not fit in
the mode that is actually set.

Found with an AI-assisted code review.

Fixes: 1da177e4c3f4 ("Linux-2.6.12-rc2")
Cc: stable@vger.kernel.org
Co-developed-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Shahak Morag <smorag@akamai.com>
---
Retested on linux-next 20261221 (x86_64, KASAN, QEMU/KVM): the bug
reproduces without this patch and does not with it.
A reproducer is available to the maintainers on request.
Tested on a KASAN kernel in QEMU (vfb, fbcon=rotate:1) with the
reproducer; not tested on real hardware.
---
 drivers/video/fbdev/core/fbcon.c | 9 +++++++++
 1 file changed, 9 insertions(+)

diff --git a/drivers/video/fbdev/core/fbcon.c b/drivers/video/fbdev/core/fbcon.c
index 2cc199343b84..1597394af5c8 100644
--- a/drivers/video/fbdev/core/fbcon.c
+++ b/drivers/video/fbdev/core/fbcon.c
@@ -2157,6 +2157,15 @@ static int fbcon_resize(struct vc_data *vc, unsigned int width,
 				FB_ACTIVATE_FORCE;
 			fb_set_var(info, &var);
 		}
+		/*
+		 * The mode is only changed for a visible text console, and
+		 * fb_set_var() may fail. Never let the text grid outgrow the
+		 * mode that is actually set: the putcs/clear/bmove helpers
+		 * (in particular the rotated ones) do not clip to it.
+		 */
+		if (virt_w > info->var.xres / virt_fw ||
+		    virt_h > info->var.yres / virt_fh)
+			return -EINVAL;
 		var_to_display(p, &info->var, info);
 		par->var = info->var;
 	}

---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261228-p-25-6d93b256fd5f

Best regards,
--  
Shahak Morag <smorag@akamai.com>

