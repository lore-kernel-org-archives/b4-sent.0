From: Wiktor Krokosz <krokosik@pm.me>
Date: Tue, 29 Dec 2026 11:48:55 +0100
Subject: [PATCH] mtd: spi-nor: do not read the status register on resume
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-spi-nor-resume-sr-v1-1-0811129592c8@pm.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDQAxG4atI1g04YRjQq0gXrf1tIzhKUktBv
 HtHu/wW723kMIVTW21k+KjrnAvCpaL+dctPsD6KSWpJQaRhX5TzbGzwdQK7caxjDIOgSSlQ6Rb
 DoN/z2V3/9vU+on8fI9r3H3Czidh1AAAA
X-Change-ID: 20261229-spi-nor-resume-sr-40441f2e9661
To: Pratyush Yadav <pratyush@kernel.org>, Michael Walle <mwalle@kernel.org>
Cc: Takahiro Kuwano <takahiro.kuwano@infineon.com>, 
 Miquel Raynal <miquel.raynal@bootlin.com>, 
 Richard Weinberger <richard@nod.at>, Vignesh Raghavendra <vigneshr@ti.com>, 
 linux-mtd@lists.infradead.org, linux-kernel@vger.kernel.org, 
 regressions@lists.linux.dev, stable@vger.kernel.org, 
 Wiktor Krokosz <krokosik@pm.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798541336; l=3662;
 i=krokosik@pm.me; s=20261229; h=from:subject:message-id;
 bh=dMgOvm0fWPpmahWcWsAWsw08SYc/ukF9BDvO4/qIZ3g=;
 b=GXlPAyDBFSn+ABGwfKZX8eOpJO3tIOJS3e+fNurqiYDUqPuxhzpgiA6KAvjs/SnUtOw6SN2d7
 JPrv1iIRKuwD8NnB+FC/mz48I+kAnuCw1a4lDTj7AyRaRQkdFuFhEnI
X-Developer-Key: i=krokosik@pm.me; a=ed25519;
 pk=jVC7A8ojxH4+0UJ3pBGh4+ZExEDEedGcvMNUICCGILU=
X-Endpoint-Received: by B4 Relay for krokosik@pm.me/20261229 with auth_id=2038
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit b7b63475903c ("mtd: spi-nor: Create a local SR cache") added a
read of the status register to spi_nor_init(). The value goes into a
cache that is used only by debugfs. The commit message says that the
cache is initialized once during early init. However, spi_nor_resume()
also calls spi_nor_init(), so the flash is now read on every resume.

On a Surface Pro 8 (Tiger Lake, intel-spi 8086:a0a4, Winbond w25q256jw),
this read can delay resume by 5 seconds. If a UEFI variable is written
while the system is running, the SPI controller stays busy until the
next reboot. The read then waits for the full INTEL_SPI_TIMEOUT, and
user space stays frozen during that time.

These are the times with pm_print_times enabled.

Before a UEFI variable is written:
  mtd mtd0: PM: mtd_cls_resume [mtd] returned 0 after 42 usecs

On each resume after it is written:
  mtd mtd0: PM: mtd_cls_resume [mtd] returned 0 after 5000068 usecs

To reproduce the problem:

  efibootmgr --bootnext XXXX && efibootmgr --delete-bootnext
  systemctl suspend

It is probably a firmware bug that the controller stays busy. Even so,
the kernel does not need to read this register on resume. Fill the cache
in spi_nor_scan() instead, so that the read happens only at probe. The
cache is still updated when the locking bits are changed.

Claude Code was used to find the cause and to write this patch.

Fixes: b7b63475903c ("mtd: spi-nor: Create a local SR cache")
Cc: stable@vger.kernel.org
Signed-off-by: Wiktor Krokosz <krokosik@pm.me>
---
I found this on 7.3.1 with the linux-surface patches, which do not
change anything in drivers/mtd. I tested the fix on the same kernel.
After a UEFI variable was written, mtd_cls_resume took 1 usec in both of
the resumes that I tested, and the screen responded immediately.

The controller was still busy during that test. Reading 4 KiB from
/dev/mtd0ro took 3 ms before the variable was written. After the two
resumes, the same read failed with ETIMEDOUT after 5 seconds.

This version is rebased on spi-nor/next. I compiled it there with W=1
but have not run it.

I have not bisected this. In 6.19.8, the resume code does not read the
status register of this flash chip.

I used Claude Code to track down the cause from the system logs and the
kernel source, and to write the patch and this text. I ran the tests on
the laptop myself.
---
 drivers/mtd/spi-nor/core.c | 7 ++++++-
 1 file changed, 6 insertions(+), 1 deletion(-)

diff --git a/drivers/mtd/spi-nor/core.c b/drivers/mtd/spi-nor/core.c
index 91e140f47..0a7015a50 100644
--- a/drivers/mtd/spi-nor/core.c
+++ b/drivers/mtd/spi-nor/core.c
@@ -3169,7 +3169,6 @@ static int spi_nor_init(struct spi_nor *nor)
 	 * protection bits are volatile. The latter is indicated by
 	 * SNOR_F_SWP_IS_VOLATILE.
 	 */
-	spi_nor_cache_sr_lock_bits(nor, NULL);
 	if (IS_ENABLED(CONFIG_MTD_SPI_NOR_SWP_DISABLE) ||
 	    (IS_ENABLED(CONFIG_MTD_SPI_NOR_SWP_DISABLE_ON_VOLATILE) &&
 	     params->flags & SNOR_F_SWP_IS_VOLATILE)) {
@@ -3532,6 +3531,12 @@ int spi_nor_scan(struct spi_nor *nor, const char *name,
 	if (ret)
 		return ret;
 
+	/*
+	 * Only debugfs uses this cache, so fill it once here. spi_nor_init() also
+	 * runs on resume, where a busy controller stalls the read for 5 seconds.
+	 */
+	spi_nor_cache_sr_lock_bits(nor, NULL);
+
 	/* Send all the required SPI flash commands to initialize device */
 	ret = spi_nor_init(nor);
 	if (ret)

---
base-commit: ded8be76c0fa9ec26ffa03e8da27c0f60f0c8c1a
change-id: 20261229-spi-nor-resume-sr-40441f2e9661

Best regards,
--  
Wiktor Krokosz <krokosik@pm.me>

