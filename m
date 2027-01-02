From: Tyler Ross <ardentsynapse@vinculumcloud.com>
Date: Sat, 02 Jan 2027 03:52:30 -0600
Subject: [PATCH v2] vt: don't draw the cursor of a hidden console
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-hidden-console-cursor-v2-1-3f93c3eb456d@vinculumcloud.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4WNQQ6CMBBFr0K6tmZaTAiuvIdhQaeDjIHWtLTRk
 N5dwAO4fMn7768iUmCK4lqtIlDmyN5toE+VwLF3D5JsNxYadAMKlBzZWnISvYt+IokpRB9kX19
 6QoBaq0Zs21eggd9H9979OCbzJFz22G6MHBcfPsdxVrv37yMrCdLWgK0xg2mgvWV2mKY04+STP
 aOfRVdK+QKZ6Q9E1AAAAA==
X-Change-ID: 20270101-hidden-console-cursor-a34aec003217
To: Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Jiri Slaby <jirislaby@kernel.org>, Helge Deller <deller@gmx.de>, 
 Andrew Morton <akpm@linux-foundation.org>, 
 Antonino Daplas <adaplas@pol.net>
Cc: Thomas Zimmermann <tzimmermann@suse.de>, linux-serial@vger.kernel.org, 
 linux-fbdev@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Tyler Ross <ardentsynapse@vinculumcloud.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798883560; l=3467;
 i=ardentsynapse@vinculumcloud.com; s=20270101; h=from:subject:message-id;
 bh=EN0vAJ6Sh8W1HhKxGRRG4DH42zb+1vejQ/G3BKhX5is=;
 b=63T+uAkyMIfWo7ke9z5ZuZ0lApNw/hVNB5uy8uMa3wIoDcCvEqWxuxK3SNAybIcHMPipUnm//
 fyhjgGqboOVB78vCXOd+HAr+mIZQGXfFL4LmEvCGbhqYHkLVhydSd6v
X-Developer-Key: i=ardentsynapse@vinculumcloud.com; a=ed25519;
 pk=T75MVYUwOiAsrzkIcb+Jj/hBrR1Prw3wsypChVg+tjE=
X-Endpoint-Received: by B4 Relay for ardentsynapse@vinculumcloud.com/20270101 with auth_id=2088
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Setting a font on a background console with KDFONTOP, or writing its
cursor position through /dev/vcsaN, puts a stray character on the
visible console. To reproduce: place the cursor of tty3 on a letter,
switch to tty1 and set a font on tty3. The letter shows up on tty1, at
the cursor position of tty3, and stays until that cell is redrawn.

Both paths call hide_cursor() for a console that may not be visible. To
hide the cursor, fbcon draws the character below it, without checking
whether the console is on the screen. The soft cursor has a similar
problem: its saved character is shared by all consoles, so it can end up
in the text of the wrong one.

Touch the cursor in hide_cursor() only if the console is visible. Still
clear the selection in any case, as before.

redraw_screen() relied on hiding the cursor of a console that is no
longer visible: it changed vc_display_fg first and then called
hide_cursor() for the old console. With the new check, the soft cursor
would stay in the text of the old console. Hide the cursor before the
switch instead.

Found by LLM-written console tests in QEMU, which compare the screen
with a full redraw.

Fixes: 3c0ebc4c07ff ("vt: hide cursor prior to font changes to avoid out-of-bound reads")
Fixes: 9477e260b7ca ("[PATCH] fbcon: Fix screen artifacts when moving cursor")
Cc: stable@vger.kernel.org
Suggested-by: Helge Deller <deller@gmx.de>
Assisted-by: LLM
Signed-off-by: Tyler Ross <ardentsynapse@vinculumcloud.com>
---
Tested in QEMU only (bochs-drm, fbcon), with KASAN and lockdep: font
changes and /dev/vcsa* on hidden consoles, normal and VT_PROCESS
switches with the soft cursor, and random console operations. Not tested
on real hardware or vgacon.

An LLM wrote the tests and helped with the analysis, the code and the 
messages. I tried a different fix first, and reviewed this one before 
sending it.
---
Changes in v2:
- Check in hide_cursor() instead of in a new function (Helge Deller).
- Hide the old cursor in redraw_screen() before the switch, so that the
  soft cursor is still removed from the old console.
- Now a single patch: the check also covers putconsxy(), which was
  patch 2 in v1.
- Link to v1: https://patch.msgid.link/20270101-hidden-console-cursor-v1-0-d30c9bbfb709@vinculumcloud.com
---
 drivers/tty/vt/vt.c | 9 ++++++---
 1 file changed, 6 insertions(+), 3 deletions(-)

diff --git a/drivers/tty/vt/vt.c b/drivers/tty/vt/vt.c
index e949c8474137..1bc100cf34f5 100644
--- a/drivers/tty/vt/vt.c
+++ b/drivers/tty/vt/vt.c
@@ -997,8 +997,10 @@ static void hide_cursor(struct vc_data *vc)
 	if (vc_is_sel(vc))
 		clear_selection();
 
-	vc->vc_sw->con_cursor(vc, false);
-	hide_softcursor(vc);
+	if (con_is_visible(vc)) {
+		vc->vc_sw->con_cursor(vc, false);
+		hide_softcursor(vc);
+	}
 }
 
 static void set_cursor(struct vc_data *vc)
@@ -1089,9 +1091,10 @@ void redraw_screen(struct vc_data *vc, int is_switch)
 			return;
 		if (!con_is_visible(vc))
 			redraw = 1;
+		/* hide_cursor() skips a console that is no longer visible. */
+		hide_cursor(old_vc);
 		*vc->vc_display_fg = vc;
 		fg_console = vc->vc_num;
-		hide_cursor(old_vc);
 		if (!con_is_visible(old_vc)) {
 			save_screen(old_vc);
 			set_origin(old_vc);

---
base-commit: 4282ca8931bb8199f569bb2bb46752b22b6b31f4
change-id: 20270101-hidden-console-cursor-a34aec003217

Best regards,
--  
Tyler Ross <ardentsynapse@vinculumcloud.com>

