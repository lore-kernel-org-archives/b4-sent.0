From: Simon Meng <ghoker51@protonmail.com>
Date: Thu, 17 Dec 2026 20:19:40 +0800
Subject: [PATCH 1/2] mtd: rawnand: meson: report busy when status polling
 times out
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-b4-meson-nand-reset-v1-1-7b14549199e5@protonmail.com>
References: <20261217-b4-meson-nand-reset-v1-0-7b14549199e5@protonmail.com>
In-Reply-To: <20261217-b4-meson-nand-reset-v1-0-7b14549199e5@protonmail.com>
To: u-boot@lists.u-boot-project.org
Cc: Dario Binacchi <dario.binacchi@amarulasolutions.com>, 
 Michael Trimarchi <michael@amarulasolutions.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Arseniy Krasnov <avkrasnov@salutedevices.com>, u-boot-amlogic@groups.io, 
 Simon Meng <ghoker51@protonmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1227;
 i=ghoker51@protonmail.com; s=lx06-pgp; h=from:subject:message-id;
 bh=pFj3mrw0ZCQREtSEN4lo5cgfM/VfSVnU/oUj3C6H4gg=;
 b=owEBiQJ2/ZANAwAIAbb8b0UVDum0AcsmYgBrI9Nf15WMjAlNpiC3Y3grqoy1p3enBGtmhtTyw
 w0veDzur2aJAk8EAAEIADkWIQQqIafb7oLS167ZbQ62/G9FFQ7ptAUCayPTXxsUgAAAAAAEAA5t
 YW51MiwyLjUrMS4xMiwyLDIACgkQtvxvRRUO6bTNMQ//aTnF/pN9gQIOSF6h+9TyF/5QzPSPrvw
 xHjmreGNRql/6h4WZHOGB4G/EPzFO62pY0rndkOuj4UMesXJ/Mancrw+k/f3dx0c66IiPXz2alm
 wgPpNfkx2KtjOl8rTwW5fkWYNRxMu1omO9FBKpHK0NTVqof3Hs0O8Bc2Mj2ch66fqtFkefBOmwh
 MVHMPscBXktn0zp8KOT5UssdJJXYCvcPaLm9gwJEr1ZHhacvSa23VRHacKwAgZ/QwcEgOx1N8D/
 aqHC5wzTu60fWI6IdppT3TtIRtDeeavUtR7VafVh+HAF72dM94LBAx1cMgkwZvuVVXuJ/5pQlbo
 JGsyh+VX/c90PwJ8il1VXNfveIblmeq6aAAFM3Cju55MSKQmC2sNqZQ8/8jHIEmied7yUMRldpN
 UFEaE+7E5YZrI8dpN8WzR0PEB4mAGmvrhX2vMqWTMxwa/jyJrB9whI23uZ/enTmJADkzI4UVD1H
 XY28cp8TFXiGU17zzfU1aQWYvl9byb2z7UVQc43V2l6Xq9WRfRC9zLBy1puBaDDtp8Opw0PMtJo
 YpaBVPKqaARSsT3fIRHF1yi7SwDRION5BbmPiQgdetVrkq3JddrYfJiigy2sFeOtlOhCbPgl1Sm
 UvkxOtUyJN7BB7NHev7fJbu0YLNf1jRHZ1GwsqbxzAcYjPgnqyXQ=
X-Developer-Key: i=ghoker51@protonmail.com; a=openpgp;
 fpr=2A21A7DBEE82D2D7AED96D0EB6FC6F45150EE9B4
X-Endpoint-Received: by B4 Relay for ghoker51@protonmail.com/lx06-pgp with auth_id=1910
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The post-increment in meson_nfc_dev_ready() leaves time_out_cnt one
past NFC_DEV_READY_TICK_MAX when the loop expires. The comparison
against the limit therefore reports a busy chip as ready. Conversely,
if the chip becomes ready on the last read, the comparison reports it
as busy.

Return success as soon as NAND_STATUS_READY is set and return zero
when the loop expires so that nand_wait_ready() can retry.

Fixes: c2e8c4d09a7a ("mtd: rawnand: Meson NAND controller support")
Signed-off-by: Simon Meng <ghoker51@protonmail.com>
---
 drivers/mtd/nand/raw/meson_nand.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/drivers/mtd/nand/raw/meson_nand.c b/drivers/mtd/nand/raw/meson_nand.c
index 7e683f49..3017b994 100644
--- a/drivers/mtd/nand/raw/meson_nand.c
+++ b/drivers/mtd/nand/raw/meson_nand.c
@@ -922,10 +922,10 @@ static int meson_nfc_dev_ready(struct mtd_info *mtd)
 
 		status = (int)chip->read_byte(mtd);
 		if (status & NAND_STATUS_READY)
-			break;
+			return 1;
 	} while (time_out_cnt++ < NFC_DEV_READY_TICK_MAX);
 
-	return time_out_cnt != NFC_DEV_READY_TICK_MAX;
+	return 0;
 }
 
 static int meson_chip_buffer_init(struct nand_chip *nand)

-- 
2.56.1

