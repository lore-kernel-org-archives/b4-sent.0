From: Tyler Ross <ardentsynapse@vinculumcloud.com>
Date: Fri, 01 Jan 2027 22:41:22 -0600
Subject: [PATCH 1/2] vt: don't draw cursor on a hidden console on font
 changes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-hidden-console-cursor-v1-1-d30c9bbfb709@vinculumcloud.com>
References: <20270101-hidden-console-cursor-v1-0-d30c9bbfb709@vinculumcloud.com>
In-Reply-To: <20270101-hidden-console-cursor-v1-0-d30c9bbfb709@vinculumcloud.com>
To: Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Jiri Slaby <jirislaby@kernel.org>, Helge Deller <deller@gmx.de>, 
 Andrew Morton <akpm@linux-foundation.org>, 
 Antonino Daplas <adaplas@pol.net>
Cc: Thomas Zimmermann <tzimmermann@suse.de>, linux-serial@vger.kernel.org, 
 linux-fbdev@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Tyler Ross <ardentsynapse@vinculumcloud.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798864941; l=2719;
 i=ardentsynapse@vinculumcloud.com; s=20270101; h=from:subject:message-id;
 bh=BZ2O/E9M7gVYFhHibMVvviSgzuOtacRFp9kjiL3HNZ0=;
 b=Lb5w3KO14eZZQPQN6XjYoeD13PFiQuc9Pw9jefBd+1Rheh1I+g1zVOXuYCa5n1GEbJv4pK6lq
 QbUoB1QOd96Bk3vAlsZFjtT+w2G1sAViRdxPe6dkEtvmhrRwOqp7QN3
X-Developer-Key: i=ardentsynapse@vinculumcloud.com; a=ed25519;
 pk=T75MVYUwOiAsrzkIcb+Jj/hBrR1Prw3wsypChVg+tjE=
X-Endpoint-Received: by B4 Relay for ardentsynapse@vinculumcloud.com/20270101 with auth_id=2088
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Setting a font on a background console with KDFONTOP (KD_FONT_OP_SET)
puts a stray character on the visible console. To reproduce: Place a
cursor on tty3 on a letter, switch to tty1, and use the KDFONTOP ioctl
on tty3. The alphanumeric symbol highlighted by the cursor will show
itself on the visible tty1, at the cursor position of tty3. The
character will be visible until redrawn.

This issue was introduced by commit 3c0ebc4c07ff ("vt: hide cursor prior
to font changes to avoid out-of-bound reads"); that commit caused
con_font_default() and con_font_set() to call hide_cursor() for any
console. To hide the cursor, fbcon then draws the character beneath it.
There's no check in fbcon_cursor() for whether the console is visible or
not, causing the character to end up on the screen of another console.

Hide the cursor only if the console is visible. A console in the
background has no cursor on the screen. Still clear its selection, as
before.

Found this issue while having an LLM write a series of tests for
console operations in QEMU, which compares the screen to a full redraw.

Fixes: 3c0ebc4c07ff ("vt: hide cursor prior to font changes to avoid out-of-bound reads")
Cc: stable@vger.kernel.org
Assisted-by: LLM
Signed-off-by: Tyler Ross <ardentsynapse@vinculumcloud.com>
---
 drivers/tty/vt/vt.c | 16 ++++++++++++++--
 1 file changed, 14 insertions(+), 2 deletions(-)

diff --git a/drivers/tty/vt/vt.c b/drivers/tty/vt/vt.c
index e949c8474137..a6add0514a5e 100644
--- a/drivers/tty/vt/vt.c
+++ b/drivers/tty/vt/vt.c
@@ -5188,6 +5188,18 @@ static int con_font_get(struct vc_data *vc, struct console_font_op *op)
 	return 0;
 }
 
+/*
+ * Only hide the cursor for a currently visible console, otherwise
+ * a hidden console may draw a character to the visible console.
+ */
+static void con_font_hide_cursor(struct vc_data *vc)
+{
+	if (con_is_visible(vc))
+		hide_cursor(vc);
+	else if (vc_is_sel(vc))
+		clear_selection();
+}
+
 static int con_font_set(struct vc_data *vc, const struct console_font_op *op)
 {
 	struct console_font font;
@@ -5223,7 +5235,7 @@ static int con_font_set(struct vc_data *vc, const struct console_font_op *op)
 		return -ENOSYS;
 
 	/* hide selection and cursor prior font changes */
-	hide_cursor(vc);
+	con_font_hide_cursor(vc);
 
 	return vc->vc_sw->con_font_set(vc, &font, vpitch, op->flags);
 }
@@ -5248,7 +5260,7 @@ static int con_font_default(struct vc_data *vc, struct console_font_op *op)
 			return -ENOSYS;
 
 		/* hide selection and cursor prior font changes */
-		hide_cursor(vc);
+		con_font_hide_cursor(vc);
 
 		int ret = vc->vc_sw->con_font_default(vc, &font, s);
 		if (ret)

-- 
2.98.0

