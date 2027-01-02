From: Tyler Ross <ardentsynapse@vinculumcloud.com>
Subject: [PATCH 0/2] vt: don't draw cursor on a hidden console
Date: Fri, 01 Jan 2027 22:41:21 -0600
Message-Id: <20270101-hidden-console-cursor-v1-0-d30c9bbfb709@vinculumcloud.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMwQrCMAyA4VcZORtIW2Hgq4iHmkYXkVYSNwZj7
 27V43f4/w1cTMXhNGxgsqhrqx3hMABPud4FtXRDpDhSoICTliIVuVVvT0GezZthTscsTJRiGKG
 3L5Obrr/v+fK3z9eH8Ps7g33/AAlQDON5AAAA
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798864941; l=1609;
 i=ardentsynapse@vinculumcloud.com; s=20270101; h=from:subject:message-id;
 bh=O7FydQADo9rFPD/6k4ejXWbZW4ZUR1EkEZ4F3ETVoak=;
 b=hv89XVszK06dtmylYKwprZERO7Wv0g0YPgkmiWA/0h2fendtpP/I/wvmAOMiyTYHmALKTxirt
 1kfsrddUIEpDTqi07Km2Z+wEIyhGPlT1G9Rji4IMDjZcKVaIfmZEced
X-Developer-Key: i=ardentsynapse@vinculumcloud.com; a=ed25519;
 pk=T75MVYUwOiAsrzkIcb+Jj/hBrR1Prw3wsypChVg+tjE=
X-Endpoint-Received: by B4 Relay for ardentsynapse@vinculumcloud.com/20270101 with auth_id=2088
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Changing the font of a background console, or its cursor position
through /dev/vcsa*, puts a stray character onto the currently visible
console. This happens because both call hide_cursor(), even for a
console that isn't currently on-screen.

The first patch fixes a regression from August 2026 which first appeared
in linux kernel v7.3. The second patch fixes a similar issue in
putconsxy() from 2006.

Steps-to-reproduce with tty1 on screen, and tty3 in the background:
    - Writing "\033[H123456789\033[1;3H" on /dev/tty3; puts the cursor
      onto number 3.
    - Change to any font on tty3 with KDFONTOP (KD_FONT_OP_SET)
    - The number 3 gets written to tty1, the third column of the first
      line.

Issue was found while testing in QEMU with bochs-drm and fbcon while
using KASAN and lockdep by comparing the screen with a full redraw. This
is also how the patches were tested. This wasn't tested on real hardware
or vgacon.

An LLM found this issue with console tests it wrote, and drafted a first
version of the fix and the messages. I rewrote the patches and messages
by hand, and the LLM then reviewed and tested the result.

---
Tyler Ross (2):
      vt: don't draw cursor on a hidden console on font changes
      vt: don't draw the cursor on a hidden console in putconsxy()

 drivers/tty/vt/vt.c | 20 +++++++++++++++++---
 1 file changed, 17 insertions(+), 3 deletions(-)
---
base-commit: 4282ca8931bb8199f569bb2bb46752b22b6b31f4
change-id: 20270101-hidden-console-cursor-a34aec003217

Best regards,
--  
Tyler Ross <ardentsynapse@vinculumcloud.com>

