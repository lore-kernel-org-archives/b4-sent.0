From: Minase Ray <nemu1.2500.o.o@gmail.com>
Date: Tue, 15 Dec 2026 21:48:03 +0900
Subject: [PATCH] rtc: mt2712: Fix year read back from 2028 onwards
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-rtc-mt2712-year-v1-1-358af570a67d@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMTQ6CQAxA4auQrm1iK4OBqxgXMHS0JvykMxoI4
 e4OuvwW720QxVQiNMUGJh+NOo0ZdCrAP9vxIah9NvCZK2JyaMnjkPhKjKu0hqGsXH0JNTkWyNV
 sEnT5HW/3v+O7e4lPxwb2/Qu4ulk2cwAAAA==
X-Change-ID: 20261215-rtc-mt2712-year-f46593f9152e
To: Eddie Huang <eddie.huang@mediatek.com>, 
 Sean Wang <sean.wang@mediatek.com>, 
 Alexandre Belloni <alexandre.belloni@bootlin.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
Cc: linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, linux-rtc@vger.kernel.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Minase Ray <nemu1.2500.o.o@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797338883; l=2098;
 i=nemu1.2500.o.o@gmail.com; s=20261215; h=from:subject:message-id;
 bh=T8YIw63+X8kE3bIiN0sy6tlaU7k4p/a2Qg9O4+h/z6o=;
 b=Ag2/b805JB+97pWhv5HAyFpGPSh7u8RKfCGVNjf2PB+TYdZiqAGAbKRCTziQpEPfwaVy+pKwx
 Ax7be1SIftzAoaJvVebVm/uTBsZyyGx3/bpV9m5oFg0/l0EayrBQJOE
X-Developer-Key: i=nemu1.2500.o.o@gmail.com; a=ed25519;
 pk=9wd0CUTSeF6wZ8XfZxKudI3ko8o+Fe2XFmlv3pc3Q4M=
X-Endpoint-Received: by B4 Relay for nemu1.2500.o.o@gmail.com/20261215 with auth_id=1884
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The year registers hold the number of years since 2000 in 7 bits. Both
readers add 100 before applying the mask instead of after it, so the sum
wraps once the register value reaches 28.

For 2028 to 2097, tm_year ends up between 0 and 69. rtc_valid_tm()
rejects that, so the time cannot be read. For 2098 to 2127, tm_year ends
up between 70 and 99, and a wrong date from 1970 to 1999 is returned as
valid.

Mask the register value first and add the offset afterwards.

Found by code inspection with the help of Claude Code, which also
drafted the fix and this message.

Fixes: 64823360a829 ("rtc: add support for the MediaTek MT2712 RTC")
Cc: stable@vger.kernel.org
Signed-off-by: Minase Ray <nemu1.2500.o.o@gmail.com>
---
 drivers/rtc/rtc-mt2712.c | 8 ++++----
 1 file changed, 4 insertions(+), 4 deletions(-)

diff --git a/drivers/rtc/rtc-mt2712.c b/drivers/rtc/rtc-mt2712.c
index 2dbd51a00..85021a843 100644
--- a/drivers/rtc/rtc-mt2712.c
+++ b/drivers/rtc/rtc-mt2712.c
@@ -148,8 +148,8 @@ static void __mt2712_rtc_read_time(struct mt2712_rtc *mt2712_rtc,
 			& MT2712_DOM_MASK;
 	tm->tm_mon  = (mt2712_readl(mt2712_rtc, MT2712_TC_MTH) - 1)
 			& MT2712_MTH_MASK;
-	tm->tm_year = (mt2712_readl(mt2712_rtc, MT2712_TC_YEA) + 100)
-			& MT2712_YEA_MASK;
+	tm->tm_year = (mt2712_readl(mt2712_rtc, MT2712_TC_YEA)
+			& MT2712_YEA_MASK) + 100;
 
 	*sec = mt2712_readl(mt2712_rtc, MT2712_TC_SEC) & MT2712_SEC_MASK;
 }
@@ -205,8 +205,8 @@ static int mt2712_rtc_read_alarm(struct device *dev, struct rtc_wkalrm *alm)
 	tm->tm_mday = mt2712_readl(mt2712_rtc, MT2712_AL_DOM) & MT2712_DOM_MASK;
 	tm->tm_mon  = (mt2712_readl(mt2712_rtc, MT2712_AL_MTH) - 1)
 		      & MT2712_MTH_MASK;
-	tm->tm_year = (mt2712_readl(mt2712_rtc, MT2712_AL_YEA) + 100)
-		      & MT2712_YEA_MASK;
+	tm->tm_year = (mt2712_readl(mt2712_rtc, MT2712_AL_YEA)
+		      & MT2712_YEA_MASK) + 100;
 
 	return 0;
 }

---
base-commit: 18bc3012f24ca15c0650f707cbaf55e49d3d64f8
change-id: 20261215-rtc-mt2712-year-f46593f9152e

Best regards,
--  
Minase Ray <nemu1.2500.o.o@gmail.com>

