From: =?utf-8?q?Jessica_H=C3=B6ck?= <thedirtypanda001@gmail.com>
Date: Thu, 17 Dec 2026 14:33:57 +0100
Subject: [PATCH] media: av7110: rename enum av7110_osd_palette_type values
 to UPPER_SNAKE_CASE
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261217-kernel-fix-av7110-osd-palette-enum-v1-1-2d84a92cbbd8@gmail.com>
X-B4-Tracking: v=1; b=H4sIAMTkI2sC/yXNwQrCMBCE4Vcpe3ahm0Mqvop4WJupRmtasmkRS
 t/dqMcPhn82MuQIo1OzUcYaLU6pQg4N9XdNN3AM1eRa58VJx0/khJGH+GZdO5GWJws864hSwEj
 Li0XhHQY5BvVUQ3NGnf9Ozpe/bbk+0Jdvmfb9A77XSt6GAAAA
X-Change-ID: 20261217-kernel-fix-av7110-osd-palette-enum-1ae62ef18da6
To: Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: linux-media@vger.kernel.org, linux-staging@lists.linux.dev, 
 =?utf-8?q?Jessica_H=C3=B6ck?= <thedirtypanda001@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797514454; l=2421;
 i=thedirtypanda001@gmail.com; h=from:subject:message-id;
 bh=M049MlOzVX3Z3XwmM5+80fZpOFWySzqPYTuNTkGOlzE=;
 b=befOC4e0N+iD3Lq9E8B60iW8AkHaQuD/QWaMVdrxFkYi26eij8tdTZrs+fSSy5uL95Vd3KD40
 acgIKdgTtlCDbWiI9LSANHldl1vUeMDuXpkYxPnqlWx0F7Y1UDSuTcZ
X-Developer-Key: i=thedirtypanda001@gmail.com; a=ed25519;
 pk=r3RWSQDcZ1ZPSZzOZaryoWMxxfJPBDViV6zfaRNeO6Q=
X-Endpoint-Received: by B4 Relay for thedirtypanda001@gmail.com/default with auth_id=1840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Rename the values of enum av7110_osd_palette_type (NoPalet, Pal1Bit,
Pal2Bit, Pal4Bit, Pal8Bit) to AV7110_OSD_PAL_* to follow the kernel
coding style and avoid CamelCase warnings reported by checkpatch.pl.

Signed-off-by: Jessica Höck <thedirtypanda001@gmail.com>
---
 drivers/staging/media/av7110/av7110_hw.c | 11 ++++++++---
 drivers/staging/media/av7110/av7110_hw.h | 10 +++++-----
 2 files changed, 13 insertions(+), 8 deletions(-)

diff --git a/drivers/staging/media/av7110/av7110_hw.c b/drivers/staging/media/av7110/av7110_hw.c
index b0bd7666d48b..af308fe2fe41 100644
--- a/drivers/staging/media/av7110/av7110_hw.c
+++ b/drivers/staging/media/av7110/av7110_hw.c
@@ -769,9 +769,14 @@ static inline int CreateOSDWindow(struct av7110 *av7110, u8 windownr,
 			     windownr, disptype, width, height);
 }
 
-static enum av7110_osd_palette_type bpp2pal[8] = {
-	Pal1Bit, Pal2Bit, 0, Pal4Bit, 0, 0, 0, Pal8Bit
-};
+static enum av7110_osd_palette_type bpp2pal[8] = { AV7110_OSD_PAL_1BIT,
+						   AV7110_OSD_PAL_2BIT,
+						   0,
+						   AV7110_OSD_PAL_4BIT,
+						   0,
+						   0,
+						   0,
+						   AV7110_OSD_PAL_8BIT };
 
 static osd_raw_window_t bpp2bit[8] = {
 	OSD_BITMAP1, OSD_BITMAP2, 0, OSD_BITMAP4, 0, 0, 0, OSD_BITMAP8
diff --git a/drivers/staging/media/av7110/av7110_hw.h b/drivers/staging/media/av7110/av7110_hw.h
index 3afe474da871..808a2125f3b8 100644
--- a/drivers/staging/media/av7110/av7110_hw.h
+++ b/drivers/staging/media/av7110/av7110_hw.h
@@ -30,11 +30,11 @@ enum av7110_type_rec_play_format {
 };
 
 enum av7110_osd_palette_type {
-	NoPalet =  0,	   /* No palette */
-	Pal1Bit =  2,	   /* 2 colors for 1 Bit Palette    */
-	Pal2Bit =  4,	   /* 4 colors for 2 bit palette    */
-	Pal4Bit =  16,	   /* 16 colors for 4 bit palette   */
-	Pal8Bit =  256	   /* 256 colors for 16 bit palette */
+	AV7110_OSD_PAL_NONE =  0,	   /* No palette */
+	AV7110_OSD_PAL_1BIT =  2,	   /* 2 colors for 1 Bit Palette    */
+	AV7110_OSD_PAL_2BIT =  4,	   /* 4 colors for 2 bit palette    */
+	AV7110_OSD_PAL_4BIT =  16,	   /* 16 colors for 4 bit palette   */
+	AV7110_OSD_PAL_8BIT =  256	   /* 256 colors for 16 bit palette */
 };
 
 /* switch defines */

---
base-commit: 75ac49dbd67ae4054bc6e9ec7174b1fa9f0372b2
change-id: 20261217-kernel-fix-av7110-osd-palette-enum-1ae62ef18da6

Best regards,
--  
Jessica Höck <thedirtypanda001@gmail.com>

