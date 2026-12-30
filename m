From: zengwenzheng <zengwenzheng@ncti-gba.cn>
Date: Wed, 30 Dec 2026 22:03:48 +0800
Subject: [PATCH] tty: pty: Send flow control characters while output is
 stopped
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-pty-xchar-v1-1-4204734223e0@ncti-gba.cn>
X-B4-Tracking: v=1; b=H4sIAEMPNWsC/yWM0Q6CMAxFf4X02SasIKK/QnzYZpWaOEmLBkP4d
 zd9PPeenBWMVdjgVK2g/BaTZ8rgdhXE0acbo1wyA9XUOWpqnOYPLvlSbPc9ddS3rjkcIfuT8lW
 WX2s4/9le4c5xLoFiBG+MQX2KY5keXhJs2xdgxibUhAAAAA==
X-Change-ID: 20261230-pty-xchar-458262841379
To: gregkh@linuxfoundation.org, jirislaby@kernel.org
Cc: linux-serial@vger.kernel.org, linux-kernel@vger.kernel.org, 
 teel4res@gmail.com
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798639429; l=3044;
 i=zengwenzheng@ncti-gba.cn; s=nctigba01; h=from:subject:message-id;
 bh=oNhu3knLlcmwka/JUdI9HgvYhc3p14DmGNlM9mGESeI=;
 b=b+xj953Lkbpnv92k8x7UuqeRlhXKq25rE0kHajql4BDRQL3Do7Tc4lmj2UAN7N2iXXiQQZDvd
 TUdWvdP4odaDSA7NOldOYf73E7u6z1glY5XLxY+WgMT1bMdkWRyWuls
X-Developer-Key: i=zengwenzheng@ncti-gba.cn; a=ed25519;
 pk=mzZOBwIIcXrlIx91GE+d+0VlVsFSE6X9j6CF09cRh+8=
X-Endpoint-Received: by B4 Relay for zengwenzheng@ncti-gba.cn/nctigba01 with auth_id=2044
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

After tcflow(fd, TCOOFF), TCIOFF and TCION succeed on a PTY but the
peer never receives the STOP or START character, even after TCOON.

Without a send_xchar callback, tty_send_xchar() tries to restart
output before calling pty_write(). TCOOFF prevents start_tty() from
restarting output, so pty_write() returns zero and the character is
lost.

Implement send_xchar for both ends of UNIX98 and legacy PTYs. Push
the character directly into the peer's flip buffer without changing
the flow control state or allowing ordinary writes to proceed.

Developed with assistance from OpenAI Codex.

Reported-by: Cheng Yongkang <teel4res@gmail.com>
Link: https://lore.kernel.org/r/20261115163638.226086-1-teel4res@gmail.com/
Signed-off-by: zengwenzheng <zengwenzheng@ncti-gba.cn>
---
I tested both ends of UNIX98 and legacy PTYs in x86_64 QEMU.
With output stopped, the peer received neither character before
the change and both characters afterwards. Ordinary nonblocking
writes still returned EAGAIN until TCOON.

This addresses the PTY part of the report only.
---
 drivers/tty/pty.c | 10 ++++++++++
 1 file changed, 10 insertions(+)

diff --git a/drivers/tty/pty.c b/drivers/tty/pty.c
index cece2efa5868..a230883b51f7 100644
--- a/drivers/tty/pty.c
+++ b/drivers/tty/pty.c
@@ -116,6 +116,12 @@ static ssize_t pty_write(struct tty_struct *tty, const u8 *buf, size_t c)
 	return tty_insert_flip_string_and_push_buffer(to->port, buf, c);
 }
 
+static void pty_send_xchar(struct tty_struct *tty, u8 ch)
+{
+	/* Flow control characters must pass even when output is stopped. */
+	tty_insert_flip_string_and_push_buffer(tty->link->port, &ch, 1);
+}
+
 /**
  *	pty_write_room	-	write space
  *	@tty: tty we are writing from
@@ -493,6 +499,7 @@ static const struct tty_operations master_pty_ops_bsd = {
 	.open = pty_open,
 	.close = pty_close,
 	.write = pty_write,
+	.send_xchar = pty_send_xchar,
 	.write_room = pty_write_room,
 	.flush_buffer = pty_flush_buffer,
 	.unthrottle = pty_unthrottle,
@@ -508,6 +515,7 @@ static const struct tty_operations slave_pty_ops_bsd = {
 	.open = pty_open,
 	.close = pty_close,
 	.write = pty_write,
+	.send_xchar = pty_send_xchar,
 	.write_room = pty_write_room,
 	.flush_buffer = pty_flush_buffer,
 	.unthrottle = pty_unthrottle,
@@ -723,6 +731,7 @@ static const struct tty_operations ptm_unix98_ops = {
 	.open = pty_open,
 	.close = pty_close,
 	.write = pty_write,
+	.send_xchar = pty_send_xchar,
 	.write_room = pty_write_room,
 	.flush_buffer = pty_flush_buffer,
 	.unthrottle = pty_unthrottle,
@@ -740,6 +749,7 @@ static const struct tty_operations pty_unix98_ops = {
 	.open = pty_open,
 	.close = pty_close,
 	.write = pty_write,
+	.send_xchar = pty_send_xchar,
 	.write_room = pty_write_room,
 	.flush_buffer = pty_flush_buffer,
 	.unthrottle = pty_unthrottle,

---
base-commit: f69035c81d74357401522b7e4275fa6d7f482a85
change-id: 20261230-pty-xchar-458262841379

Best regards,
--  
zengwenzheng <zengwenzheng@ncti-gba.cn>

