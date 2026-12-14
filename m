From: Weidong Wang <weidongw@illinois.edu>
Date: Mon, 14 Dec 2026 02:01:09 -0600
Subject: [PATCH] fbdev: ssd1307fb: Free video memory with free_pages()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-kbug-l945-v1-1-28afbc3bc707@illinois.edu>
X-B4-Tracking: v=1; b=H4sIAESiH2sC/yXM0QpAMBSA4VfRubayNTSvIhc2BweNNpOSdzdcf
 vX3X+DREXqokgscHuRptRE8TcCMrR2QURcNIhMFF1yyWYeBLUrmrMi5RNV3WMoMYr857On8XnX
 z2wc9odnfAdz3AzxqovltAAAA
X-Change-ID: 20261214-kbug-l945-6514e9fde740
To: Helge Deller <deller@gmx.de>
Cc: Abdun Nihaal <nihaal@cse.iitm.ac.in>, 
 Maxime Ripard <mripard@kernel.org>, linux-fbdev@vger.kernel.org, 
 dri-devel@lists.freedesktop.org, Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797235268; l=2131;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=JPW+mvinzsFI4nQ7UTElvrmpf/g6rc5sa0WrwQDJSPo=;
 b=uzYK6MPAs21KVTWis4TTGjhqxFVQ/i9dwKf7vUXVZkwF8c2kZ1gWG0biL2y2VM+NkGHuBD3/r
 ewSBGqm/8VcA9ED27IPWAq4wTeMCOp8DBjL4556b90d2UYcXVf87QUR
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The video memory is allocated with __get_free_pages(), which returns a
kernel virtual address, but the probe error path and ssd1307fb_remove()
pass that address to __free_pages(), which expects a struct page. The
page allocator then operates on framebuffer data as if it were a struct
page, so the buffer is leaked or unrelated memory is corrupted.

Use free_pages() with the virtual address instead.

Found by a static analysis tool.

Fixes: facd94bc458a ("fbdev: ssd1307fb: Allocate page aligned video memory.")
Fixes: 164312662ae9 ("fbdev: ssd1307fb: fix potential page leak in ssd1307fb_probe()")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/video/fbdev/ssd1307fb.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/video/fbdev/ssd1307fb.c | 5 +++--
 1 file changed, 3 insertions(+), 2 deletions(-)

diff --git a/drivers/video/fbdev/ssd1307fb.c b/drivers/video/fbdev/ssd1307fb.c
index dbe5dc67e044..60068d9eb228 100644
--- a/drivers/video/fbdev/ssd1307fb.c
+++ b/drivers/video/fbdev/ssd1307fb.c
@@ -830,7 +830,7 @@ static int ssd1307fb_probe(struct i2c_client *client)
 reset_oled_error:
 	fb_deferred_io_cleanup(info);
 fb_defio_error:
-	__free_pages(vmem, get_order(vmem_size));
+	free_pages((unsigned long)vmem, get_order(vmem_size));
 fb_alloc_error:
 	framebuffer_release(info);
 	return ret;
@@ -851,7 +851,8 @@ static void ssd1307fb_remove(struct i2c_client *client)
 	if (par->vbat_reg)
 		regulator_disable(par->vbat_reg);
 	fb_deferred_io_cleanup(info);
-	__free_pages(__va(info->fix.smem_start), get_order(info->fix.smem_len));
+	free_pages((unsigned long)info->screen_buffer,
+		   get_order(info->fix.smem_len));
 	framebuffer_release(info);
 }
 

---
base-commit: c9890c55ad375fc03b0ac54aa4b7b238fdc1c306
change-id: 20261214-kbug-l945-6514e9fde740

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

