From: Joseph Morse <still_@mailum.com>
Date: Fri, 01 Jan 2027 10:02:09 -0500
Subject: [PATCH] staging: fbtft: fix alignment in init_display()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-fbtft-tinylcd-clean-v1-1-359e5e94477d@mailum.com>
X-B4-Tracking: v=1; b=H4sIAPC/N2sC/x3MQQqAIBBA0avErBsYM0i6SrQwG2sgLFSiiO6et
 HyL/x9IHIUT9NUDkU9JsocCVVfgVhsWRpmLoaGmI0UK/ZR9xizh3tyMbmMb0GgyndXGKWqhlEd
 kL9d/Hcb3/QDbpWEpZQAAAA==
X-Change-ID: 20270101-fbtft-tinylcd-clean-83087a38c104
To: Andy Shevchenko <andy@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: dri-devel@lists.freedesktop.org, linux-fbdev@vger.kernel.org, 
 linux-staging@lists.linux.dev, Joseph Morse <still_@mailum.com>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798815756; l=1094;
 i=still_@mailum.com; h=from:subject:message-id;
 bh=Nxs83Ddp6fzNqWNLgnVWibIug9oiSp1yEodfCfb7lgE=;
 b=tCC3lDYJJ4h6UR9nb2RUHtzfW/B77ZoLqKnVgf57f/0L2idFG1643HyYjZjwYp94ZVt1jvUzt
 s9OnJ3zbn08BYC6bSX5MrEu2YKD0Tivaxd0BUPnDAL8qPpxSSSRtzGw
X-Developer-Key: i=still_@mailum.com; a=ed25519;
 pk=d7bcGc+qnTDxWd1aJoR3V3NFdLQI+2CPCFcfY0+641o=
X-Endpoint-Received: by B4 Relay for still_@mailum.com/default with auth_id=2077
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Align the continuation line in write_reg() with the opening parenthesis,
as flagged by checkpatch.

Signed-off-by: Joseph Morse <still_@mailum.com>
---
 drivers/staging/fbtft/fb_tinylcd.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/staging/fbtft/fb_tinylcd.c b/drivers/staging/fbtft/fb_tinylcd.c
index afa8f1c740c568ae675ab1e658c73e75edbf3b8b..d58b1247262bd5459457b55e63388922181ffed1 100644
--- a/drivers/staging/fbtft/fb_tinylcd.c
+++ b/drivers/staging/fbtft/fb_tinylcd.c
@@ -38,7 +38,7 @@ static int init_display(struct fbtft_par *par)
 	write_reg(par, 0xE5, 0x00);
 	write_reg(par, 0xF0, 0x36, 0xA5, 0x53);
 	write_reg(par, 0xE0, 0x00, 0x35, 0x33, 0x00, 0x00, 0x00,
-		       0x00, 0x35, 0x33, 0x00, 0x00, 0x00);
+		  0x00, 0x35, 0x33, 0x00, 0x00, 0x00);
 	write_reg(par, MIPI_DCS_SET_PIXEL_FORMAT, 0x55);
 	write_reg(par, MIPI_DCS_EXIT_SLEEP_MODE);
 	fsleep(250);

---
base-commit: 4282ca8931bb8199f569bb2bb46752b22b6b31f4
change-id: 20270101-fbtft-tinylcd-clean-83087a38c104

Best regards,
-- 
Joseph Morse <still_@mailum.com>

