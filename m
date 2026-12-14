From: Weidong Wang <weidongw@illinois.edu>
Date: Mon, 14 Dec 2026 17:35:31 -0600
Subject: [PATCH] fbdev: xen-fbfront: Fix off-by-one in xenfb_setcolreg()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-kbug-l2905-v1-1-5166383f0037@illinois.edu>
X-B4-Tracking: v=1; b=H4sIAEJ9IGsC/yXMQQ5AMBBA0avIrDXRiUq4ilhoDQZBWhVJ4+6K5
 Vv8H8CRZXJQJQEsnex4WyNkmoAZ23UgwV00YIaFRJmLWftBLFhmSpRGS42qQJO3EIPdUs/XN6u
 b387riczxHuC+H7606wBuAAAA
X-Change-ID: 20261214-kbug-l2905-9cb1b2562c4a
To: Helge Deller <deller@gmx.de>
Cc: Markus Armbruster <armbru@redhat.com>, linux-fbdev@vger.kernel.org, 
 dri-devel@lists.freedesktop.org, Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797291330; l=1545;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=SdLUTAOyNaqmMTn1TzAuP41yPn/kUvItI/0vg6LJKgE=;
 b=YRlNGTefDrxXOaueg9s981SedoUqTVm0p72v2DiGyfiT79AN3WYFWzQzBrfxtwjhDSGJHl7tW
 V5zYHlJ1ooVCePKh4AIdYkSh/K2i5oiQq9hpUPDvNEfugkHNJ6dkhcR
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

xenfb_setcolreg() rejects regno only when it is greater than
info->cmap.len (256), so regno 256 is accepted and written to
pseudo_palette[256], one entry past the 256-entry array at the end of
the fb_info allocation. FBIOPUTCMAP with start 256 reaches this
out-of-bounds write. Reject regno >= info->cmap.len.

Found by a static analysis tool.

Fixes: 4ee36dc08e5c ("xen pvfb: Para-virtual framebuffer, keyboard and pointer driver")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/video/fbdev/xen-fbfront.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/video/fbdev/xen-fbfront.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/video/fbdev/xen-fbfront.c b/drivers/video/fbdev/xen-fbfront.c
index 7ef909d4242d..c6160f80e0b1 100644
--- a/drivers/video/fbdev/xen-fbfront.c
+++ b/drivers/video/fbdev/xen-fbfront.c
@@ -216,7 +216,7 @@ static int xenfb_setcolreg(unsigned regno, unsigned red, unsigned green,
 {
 	u32 v;
 
-	if (regno > info->cmap.len)
+	if (regno >= info->cmap.len)
 		return 1;
 
 #define CNVT_TOHW(val, width) ((((val)<<(width))+0x7FFF-(val))>>16)

---
base-commit: 058c75486a8d17fb17ab6a6cdd99189690adddd6
change-id: 20261214-kbug-l2905-9cb1b2562c4a

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

