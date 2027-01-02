From: Demeter Barna <me@fromdisposition.org>
Date: Sat, 02 Jan 2027 18:47:14 +0000
Subject: [PATCH v2] ASoC: codecs: lpass-tx-macro: Restore SWR mic clocks
 after suspend
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-lpass-tx-swr-mic-clk-v2-1-8543a6d57e4e@fromdisposition.org>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4WOQQ6CMBBFr0K6dowtoODKexgWpQwwCpR0KmIId
 7fgAVy+5P/3/yIYHSGLa7QIhxMx2SGAOkTCtHpoEKgKLNRJnaWSOXSjZgY/A78d9GTAdE8wSSp
 1lSZZbKQI1dFhTfOuvRc/5lf5QOM315Zoib11n313klvuz8QkQQKaUpcp5vqSxbfa2b4iHi2TD
 6+P1jWiWNf1C5Op2c3UAAAA
X-Change-ID: 20261219-lpass-tx-swr-mic-clk-c451ad5483c1
To: Srinivas Kandagatla <srini@kernel.org>, Mark Brown <broonie@kernel.org>
Cc: Liam Girdwood <lgirdwood@gmail.com>, Jaroslav Kysela <perex@perex.cz>, 
 Takashi Iwai <tiwai@suse.com>, 
 Ajay Kumar Nandam <ajay.nandam@oss.qualcomm.com>, 
 Ravi Hothi <ravi.hothi@oss.qualcomm.com>, linux-sound@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, stable@vger.kernel.org, 
 Demeter Barna <me@fromdisposition.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798915638; l=2703;
 i=me@fromdisposition.org; s=20261012; h=from:subject:message-id;
 bh=JBurPvqLqCXdLOoa2aHemigrvTPmHRrOuRy3FoZ6mRE=;
 b=od2KQvkzIuziz1er8d35uZ+BodyIy8whnYv1btzse1QzO+3n3HUxcimFGUg9tJ3MYcl+ok05Y
 4e3RURMivS6CZyZvXIo/ODw0g1k4pQcPudZsn4tQJSqCIaSRJRyCBFU
X-Developer-Key: i=me@fromdisposition.org; a=ed25519;
 pk=S0QFlGq1BQEaAtPPdAH8YKEOXMeRuSkTgctXuvtU+1Y=
X-Endpoint-Received: by B4 Relay for me@fromdisposition.org/20261012 with auth_id=1163
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

TX_TOP_CSR_SWR_AMIC0/1_CTL are set to 0 in component probe. Since
commit b9b23e72abef ("ASoC: codecs: lpass-tx-macro: switch to PM clock
framework for runtime PM") the macro and dcodec clocks are released in
runtime suspend, which resets both registers to 0x0e. They are volatile
since commit b396071681ca ("ASoC: codecs: tx-macro: Mark AMIC control
registers as volatile"), so regcache_sync() does not restore them, and
capture from a SoundWire microphone is all zeros.

Cache them again, with the reset value as the default, so that the sync
writes the 0 back.

Fixes: b9b23e72abef ("ASoC: codecs: lpass-tx-macro: switch to PM clock framework for runtime PM")
Cc: stable@vger.kernel.org
Signed-off-by: Demeter Barna <me@fromdisposition.org>
---
The sc7280 override looks redundant now. I left it in place so that the
patch applies to 7.3 and 7.4.

Tested on the Razer Edge 5G (SM8350, WCD9380), headset path. Capture has
data after runtime suspend, in a stream kept open across s2idle, and
after a live DEC0 MUX switch to SWR_MIC (all zeros with v1).

Changes in v2:
- Cache the registers instead of writing them on decimator power up;
  this also covers a live DECn MUX switch.
- Drop the held-clocks test result: other users held the clocks too, so
  it proved nothing.
- Link to v1: https://patch.msgid.link/20261219-lpass-tx-swr-mic-clk-v1-1-ecbab5e9a783@fromdisposition.org
---
 sound/soc/codecs/lpass-tx-macro.c | 6 ++----
 1 file changed, 2 insertions(+), 4 deletions(-)

diff --git a/sound/soc/codecs/lpass-tx-macro.c b/sound/soc/codecs/lpass-tx-macro.c
index 313b783de..3c9160219 100644
--- a/sound/soc/codecs/lpass-tx-macro.c
+++ b/sound/soc/codecs/lpass-tx-macro.c
@@ -386,8 +386,8 @@ static struct reg_default tx_defaults[] = {
 	{ CDC_TX_TOP_CSR_SWR_DMIC1_CTL, 0x00},
 	{ CDC_TX_TOP_CSR_SWR_DMIC2_CTL, 0x00},
 	{ CDC_TX_TOP_CSR_SWR_DMIC3_CTL, 0x00},
-	{ CDC_TX_TOP_CSR_SWR_AMIC0_CTL, 0x00},
-	{ CDC_TX_TOP_CSR_SWR_AMIC1_CTL, 0x00},
+	{ CDC_TX_TOP_CSR_SWR_AMIC0_CTL, 0x0E},
+	{ CDC_TX_TOP_CSR_SWR_AMIC1_CTL, 0x0E},
 	{ CDC_TX_INP_MUX_ADC_MUX0_CFG0, 0x00},
 	{ CDC_TX_INP_MUX_ADC_MUX0_CFG1, 0x00},
 	{ CDC_TX_INP_MUX_ADC_MUX1_CFG0, 0x00},
@@ -539,8 +539,6 @@ static bool tx_is_volatile_register(struct device *dev, unsigned int reg)
 	case CDC_TX_TOP_CSR_SWR_DMIC1_CTL:
 	case CDC_TX_TOP_CSR_SWR_DMIC2_CTL:
 	case CDC_TX_TOP_CSR_SWR_DMIC3_CTL:
-	case CDC_TX_TOP_CSR_SWR_AMIC0_CTL:
-	case CDC_TX_TOP_CSR_SWR_AMIC1_CTL:
 		return true;
 	}
 	return false;

---
base-commit: 7fb701e686ca2395cb196a473617499557d0e56c
change-id: 20261219-lpass-tx-swr-mic-clk-c451ad5483c1

Best regards,
--  
Demeter Barna <me@fromdisposition.org>

