From: Shahak Morag <smorag@akamai.com>
Date: Tue, 29 Dec 2026 14:58:52 +0200
Subject: [PATCH] fbdev: omap2: take the mmap length from the pinned region
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-p-21-v1-1-1ae98ce64fea@akamai.com>
X-B4-Tracking: v=1; b=H4sIAIuuM2sC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIyML3QJdI0PdJAtDSyMj42QLY4sUJaDSgqLUtMwKsDHRsRB+cWlSVmp
 yCUivUm0tAIG0QuJoAAAA
X-Change-ID: 20261228-p-21-b819223c838d
To: Helge Deller <deller@gmx.de>, Hongling Zeng <zenghongling@kylinos.cn>
Cc: linux-omap@vger.kernel.org, linux-fbdev@vger.kernel.org, 
 dri-devel@lists.freedesktop.org, Arad Cohen <arcohen@akamai.com>, 
 stable@vger.kernel.org, Shahak Morag <smorag@akamai.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798549131; l=2892;
 i=smorag@akamai.com; s=20261228; h=from:subject:message-id;
 bh=jRfsvhoI3+BIrFWfZUXw6V/vdMibMWX67k1htjJsC6k=;
 b=9kaUEHQV7ue2UuZaU/FnzbHdIAtYlkhFEtl2mGUtlWzQl7rsbCi7MGmO5KxEXGJxrJswh9e99
 OCGj9/f3QOVC1ja2I6dutQLT/zbRNkucl4ZgsMIjxFvWhwAJWWwaX4C
X-Developer-Key: i=smorag@akamai.com; a=ed25519;
 pk=q1prGq9QL1BKPmff6tqQEAiGPqJMbq6axbIXMryVotQ=
X-Endpoint-Received: by B4 Relay for smorag@akamai.com/20261228 with auth_id=2027
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit 7958e67375aa ("fbdev: omap2: fix use-after-free in omapfb_mmap")
made omapfb_mmap() take the start address from the region it pins (rg)
instead of from ofbi->region, but the length is still taken from
fbi->fix.smem_len. OMAPFB_SETUP_PLANE does not serialize against
fb_mmap(): it can switch ofbi->region and update fix.smem_len in
set_fb_fix() after omapfb_mmap() has pinned the old region. The mapping
then starts at the old region but has the length of the new one, and
vm_iomap_memory() maps whatever memory follows the old region into user
space.

Take the length from rg too: rg->size, as set_fb_fix() uses, or in the
VRFB case the size of the 0 angle view that omap_vrfb_map_angle()
mapped, and 0 if that view is not set up (e.g. after the region was
freed), so that mmap() fails then.

Found with an AI-assisted code review (Claude Code).
Not tested on OMAP hardware.

Fixes: 7958e67375aa ("fbdev: omap2: fix use-after-free in omapfb_mmap")
Cc: stable@vger.kernel.org
Co-developed-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Shahak Morag <smorag@akamai.com>
---
Compile-tested on linux-next 20261221 (x86_64, COMPILE_TEST, W=1).
---
 drivers/video/fbdev/omap2/omapfb/omapfb-main.c | 18 +++++++++++++-----
 1 file changed, 13 insertions(+), 5 deletions(-)

diff --git a/drivers/video/fbdev/omap2/omapfb/omapfb-main.c b/drivers/video/fbdev/omap2/omapfb/omapfb-main.c
index b58ef8ed9113..32d51b092640 100644
--- a/drivers/video/fbdev/omap2/omapfb/omapfb-main.c
+++ b/drivers/video/fbdev/omap2/omapfb/omapfb-main.c
@@ -1089,7 +1089,6 @@ static const struct vm_operations_struct mmap_user_ops = {
 static int omapfb_mmap(struct fb_info *fbi, struct vm_area_struct *vma)
 {
 	struct omapfb_info *ofbi = FB2OFB(fbi);
-	struct fb_fix_screeninfo *fix = &fbi->fix;
 	struct omapfb2_mem_region *rg;
 	unsigned long start;
 	u32 len;
@@ -1099,12 +1098,21 @@ static int omapfb_mmap(struct fb_info *fbi, struct vm_area_struct *vma)
 
 	rg = omapfb_get_mem_region(ofbi->region);
 
-	if (ofbi->rotation_type == OMAP_DSS_ROT_VRFB)
+	/*
+	 * Take the length from rg as well: fix->smem_len can already
+	 * describe a different region if OMAPFB_SETUP_PLANE has run.
+	 */
+	if (ofbi->rotation_type == OMAP_DSS_ROT_VRFB) {
 		start = rg->vrfb.paddr[0];
-	else
+		/* the 0 angle view, as mapped by omap_vrfb_map_angle() */
+		len = 0;
+		if (rg->vrfb.vaddr[0])
+			len = rg->vrfb.yres * OMAP_VRFB_LINE_LEN *
+			      rg->vrfb.bytespp;
+	} else {
 		start = rg->paddr;
-
-	len = fix->smem_len;
+		len = rg->size;
+	}
 
 	DBG("user mmap region start %lx, len %d, off %lx\n", start, len,
 			vma->vm_pgoff << PAGE_SHIFT);

---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261228-p-21-b819223c838d

Best regards,
--  
Shahak Morag <smorag@akamai.com>

