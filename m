From: Tyler Ross <ardentsynapse@vinculumcloud.com>
Date: Fri, 01 Jan 2027 22:41:23 -0600
Subject: [PATCH 2/2] vt: don't draw the cursor on a hidden console in
 putconsxy()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-hidden-console-cursor-v1-2-d30c9bbfb709@vinculumcloud.com>
References: <20270101-hidden-console-cursor-v1-0-d30c9bbfb709@vinculumcloud.com>
In-Reply-To: <20270101-hidden-console-cursor-v1-0-d30c9bbfb709@vinculumcloud.com>
To: Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Jiri Slaby <jirislaby@kernel.org>, Helge Deller <deller@gmx.de>, 
 Andrew Morton <akpm@linux-foundation.org>, 
 Antonino Daplas <adaplas@pol.net>
Cc: Thomas Zimmermann <tzimmermann@suse.de>, linux-serial@vger.kernel.org, 
 linux-fbdev@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, Tyler Ross <ardentsynapse@vinculumcloud.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798864941; l=1464;
 i=ardentsynapse@vinculumcloud.com; s=20270101; h=from:subject:message-id;
 bh=0mJrd1XX/sRUvk5pFFGCmzoTxCFJu3Sk50k9i3DCwbA=;
 b=WJM2X74qn6OV6S7AWazIp+IpWHcmhMBJGCKti3NnTmh7RS1KEtdTvlZZHyFYsmmI1cURo87sO
 rLLV5ZKQpmDBVbVWAUfvu90NDSFJltD9Le5xe2b8YX0K+jXQs9HNG0u
X-Developer-Key: i=ardentsynapse@vinculumcloud.com; a=ed25519;
 pk=T75MVYUwOiAsrzkIcb+Jj/hBrR1Prw3wsypChVg+tjE=
X-Endpoint-Received: by B4 Relay for ardentsynapse@vinculumcloud.com/20270101 with auth_id=2088
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Writing the cursor position of a console in the background through
/dev/vcsaN can put a stray character on the visible console. It will
draw the character below the old cursor position from the hidden
console.

A call to putconsxy() on any console will call hide_cursor(). To hide
the cursor, fbcon writes the character below it and doesn't check
whether the console is visible. set_cursor(), which putconsxy() calls
afterwards, will do the appropriate check.

Hide the cursor only if the console is visible.

This issue was found and confirmed during LLM-designed console tests in
QEMU, by reading the other callers of hide_cursor() after discovering
the same issue while testing font changes.

Fixes: 9477e260b7ca ("[PATCH] fbcon: Fix screen artifacts when moving cursor")
Assisted-by: LLM
Signed-off-by: Tyler Ross <ardentsynapse@vinculumcloud.com>
---
 drivers/tty/vt/vt.c | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/drivers/tty/vt/vt.c b/drivers/tty/vt/vt.c
index a6add0514a5e..1a2af323cf79 100644
--- a/drivers/tty/vt/vt.c
+++ b/drivers/tty/vt/vt.c
@@ -5334,7 +5334,9 @@ void getconsxy(const struct vc_data *vc, unsigned char xy[static 2])
 
 void putconsxy(struct vc_data *vc, unsigned char xy[static const 2])
 {
-	hide_cursor(vc);
+	/* Only hide a cursor on a visible console. */
+	if (con_is_visible(vc))
+		hide_cursor(vc);
 	gotoxy(vc, xy[0], xy[1]);
 	set_cursor(vc);
 }

-- 
2.98.0

