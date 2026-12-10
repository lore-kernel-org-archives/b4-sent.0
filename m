From: "Alex A. Mihaylov" <minimumlaw@rambler.ru>
Subject: [PATCH 0/3] ASoC: tlv320aic32x4: Fix HP gain limit, PLL P
 selection, and add MAL/MAR bypass
Date: Thu, 10 Dec 2026 14:46:18 +0300
Message-Id: <20261210-tlv320aic32x4-fixes-v1-0-243ae2f62b1a@rambler.ru>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3LTQqAIBBA4avErBN0FPu5SrQoG2sgLDRCiO6et
 Px4vAcSRaYEffVApJsTH6FA1RW4bQorCV6KASVahUqKa781yomdxmyE50xJoPTaNHOHtm2hnGe
 kP5RxGN/3AyWKlU9lAAAA
X-Change-ID: 20261210-tlv320aic32x4-fixes-20f347b92688
To: Shenghao Ding <shenghao-ding@ti.com>, Kevin Lu <kevin-lu@ti.com>, 
 Baojun Xu <baojun.xu@ti.com>, Sen Wang <sen@ti.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, linux-kernel@vger.kernel.org, 
 "Alex A. Mihaylov" <minimumlaw@rambler.ru>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796903186; l=747;
 i=minimumlaw@rambler.ru; s=20261210; h=from:subject:message-id;
 bh=y4kxBPGuErUBVwcFFvVuhaWUfCR5YGeKD4ukFUPMZQw=;
 b=gPAEjoVoVdtW64I5xLGXZfxGHwdbViUx+gyfX2jqpyOO8MM4bFe6rngkhhfB2OU9pyS6wE5Z1
 Vq+K9UIuKxWDg4ka1LeHd5BO45qaFoo2mkGzWKLUr+6MzOMg6PnW+Ss
X-Developer-Key: i=minimumlaw@rambler.ru; a=ed25519;
 pk=i0ApWt9Y9H+PQlEAgMFGcUuO62sOAccYMwNok0JTlhg=
X-Endpoint-Received: by B4 Relay for minimumlaw@rambler.ru/20261210 with auth_id=1824
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Signed-off-by: Alex A. Mihaylov <minimumlaw@rambler.ru>
---
Alex A. Mihaylov (3):
      ASoC: tlv320aic32x4: Fix maximum HP driver gain limit to +14dB
      ASoC: tlv320aic32x4: Fix PLL P=8 readout and optimize P divider selection
      ASoC: tlv320aic32x4: Add MAL/MAR analog bypass mixer controls and DAPM routes

 sound/soc/codecs/tlv320aic32x4-clk.c | 65 +++++++++++++++++++++++++++---------
 sound/soc/codecs/tlv320aic32x4.c     | 35 ++++++++++++++++---
 sound/soc/codecs/tlv320aic32x4.h     |  4 +++
 3 files changed, 84 insertions(+), 20 deletions(-)
---
base-commit: fefeac395b70f9c44f5cc60a85378825d43d9287
change-id: 20261210-tlv320aic32x4-fixes-20f347b92688

Best regards,
-- 
Alex A. Mihaylov <minimumlaw@rambler.ru>

