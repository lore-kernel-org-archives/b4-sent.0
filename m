From: Fil Dunsky <filipp.dunsky@gmail.com>
Date: Sat, 19 Dec 2026 17:39:06 +0300
Subject: [PATCH v16 3/7] mtd: rawnand: macronix: preserve OTP errors on
 mode exit
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-b4-cs7542-nand-v16-3-76c5fac6bae5@gmail.com>
References: <20261219-b4-cs7542-nand-v16-0-76c5fac6bae5@gmail.com>
In-Reply-To: <20261219-b4-cs7542-nand-v16-0-76c5fac6bae5@gmail.com>
To: Miquel Raynal <miquel.raynal@bootlin.com>, 
 Richard Weinberger <richard@nod.at>, Vignesh Raghavendra <vigneshr@ti.com>, 
 Arseniy Krasnov <AVKrasnov@sberdevices.ru>, 
 Thomas Gleixner <tglx@inhell4.tec.linutronix.de>, 
 David Woodhouse <dwmw2@infradead.org>, Fil Dunsky <filipp.dunsky@gmail.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Philipp Zabel <p.zabel@pengutronix.de>
Cc: linux-mtd@lists.infradead.org, linux-kernel@vger.kernel.org, 
 devicetree@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797691144; l=2025;
 i=filipp.dunsky@gmail.com; s=20260930; h=from:subject:message-id;
 bh=qMTUvcsUh3NGVC8fjdcp4kC2lvEXmjO1RROaSbKDwF4=;
 b=Ch35uRXmEZ+TT5FkOhrak5sQpRP7ux0gRcVzGM6dj8ZJf+Y9F5o9JGbAKLryM9OIlPltlrkJR
 YRYDMayszzKAPeqyr6jDGE6fwWKJuuZP6rYl7fgoxQoqCebPF9cbNJf
X-Developer-Key: i=filipp.dunsky@gmail.com; a=ed25519;
 pk=JAYP8e2rJ54DHOmhNtXud8rl1igAaAXoOHxtJmVXI1g=
X-Endpoint-Received: by B4 Relay for filipp.dunsky@gmail.com/20260930 with auth_id=1085
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A successful exit from OTP mode can turn an earlier read or write
error into success. Return the original error in preference to a
cleanup failure and report the number of bytes transferred before
the first failure.

Fixes: e87161321a40 ("mtd: rawnand: macronix: OTP access for MX30LFxG18AC")
Signed-off-by: Fil Dunsky <filipp.dunsky@gmail.com>
---
 drivers/mtd/nand/raw/nand_macronix.c | 14 ++++++--------
 1 file changed, 6 insertions(+), 8 deletions(-)

diff --git a/drivers/mtd/nand/raw/nand_macronix.c b/drivers/mtd/nand/raw/nand_macronix.c
index 4fe7036ae9921..de0cd308c3239 100644
--- a/drivers/mtd/nand/raw/nand_macronix.c
+++ b/drivers/mtd/nand/raw/nand_macronix.c
@@ -374,10 +374,10 @@ static int __macronix_30lfxg18ac_rw_otp(struct mtd_info *mtd,
 					u_char *buf, bool write)
 {
 	struct nand_chip *nand;
-	size_t bytes_handled;
+	size_t bytes_handled = 0;
 	off_t offs_in_page;
 	u64 page;
-	int ret;
+	int ret, cleanup;
 
 	nand = mtd_to_nand(mtd);
 	nand_get_device(nand);
@@ -390,7 +390,6 @@ static int __macronix_30lfxg18ac_rw_otp(struct mtd_info *mtd,
 	page = offs_in_flash;
 	/* 'page' will be result of division. */
 	offs_in_page = do_div(page, MACRONIX_30LFXG18AC_OTP_PAGE_SIZE);
-	bytes_handled = 0;
 
 	while (bytes_handled < len &&
 	       page < MACRONIX_30LFXG18AC_OTP_PAGES) {
@@ -415,21 +414,20 @@ static int __macronix_30lfxg18ac_rw_otp(struct mtd_info *mtd,
 		page++;
 	}
 
-	*retlen = bytes_handled;
-
 out_otp:
+	*retlen = bytes_handled;
 	if (ret)
 		dev_err(&mtd->dev, "failed to perform OTP IO: %i\n", ret);
 
-	ret = macronix_30lfxg18ac_otp_disable(nand);
-	if (ret)
+	cleanup = macronix_30lfxg18ac_otp_disable(nand);
+	if (cleanup)
 		dev_err(&mtd->dev, "failed to leave OTP mode after %s\n",
 			write ? "write" : "read");
 
 	nand_deselect_target(nand);
 	nand_release_device(nand);
 
-	return ret;
+	return ret ?: cleanup;
 }
 
 static int macronix_30lfxg18ac_write_otp(struct mtd_info *mtd, loff_t to,

-- 
2.53.0

