From: David Heidelberg <david@ixit.cz>
Subject: [PATCH 0/4] ASoC: qcom: Fix WCD MBHC false jack detection on
 jackless boards
Date: Sun, 13 Dec 2026 19:38:11 +0100
Message-Id: <20261213-wcd-mbhc-no-jack-v1-0-40a3cda068d0@ixit.cz>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ6CMBBA0auQWTuJHQymXsW4aIfRDsZCWhSTh
 rtbYfkW/xfIklQyXJoCST6adYwV5tAABxcfgtpXAx2pM2RaXLjHlw+MccTB8ROtPZE9szUsAjW
 bktz1uy2vt9357Qfh+f+Bdf0BprUN0XQAAAA=
X-Change-ID: 20261213-wcd-mbhc-no-jack-994297c91cee
To: Srinivas Kandagatla <srini@kernel.org>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 phone-devel@vger.kernel.org, David Heidelberg <david@ixit.cz>, 
 stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1783; i=david@ixit.cz;
 h=from:subject:message-id; bh=eUM4EPfrUHGIesOlc3/+28Kmm4JutPaBU2WN23s7MoU=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrHuYZP/p1yLwWtWiFl4XhItOnxTOw6DWiyS6ym
 TOYj65tk2aJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCax7mGQAKCRBgAj/E00kg
 cuwZEACO0NNcvkTvRpHlzIMNHekHzcST/W7uzakw8eiM8hLylhdcW+EryMD8tM5t+QLdCnCMmFj
 gJ61YM4+K+OY/k2sj6r7Ypobgn5KJpXCjrY5SezQ1EPK0Lb9HDYpB2GIKQqEVD5KM8vKBYogcj1
 XLmAhPpBnSRYFLvZWK+q47IEUVD9mAB51FBsxRmZNAnULK3lNg0AViVn8WNEYrmlUy0P20DbIyU
 wVRyua+IrbTpssabtO3VCPz1QZKTJH9Q2STtU5UaZwt5ZGzHvdCXcFr0fJOcwWZO0SJu7ZM8fGL
 A6gfzWXrP4vkum30u0U8BQ/VjPDdsByQ3T4vLKtT8Fsud1LEvAvN3l8zBTKa7VUm1m2rEJbgpLz
 OoT/K2ODVpUdvkRXQvtv/Gv3T1cfXVZalHvZmHvmaFU9vBWhDenH+2xFxfZHBipdoICkw5nPnRJ
 YkpJKeLombhm/Uo7aSv6pzuQ8JafO3F163Y9ldeeJ+Fr9FehzO/w8Up2wvpD0MYlD58kD/+ILiG
 lHAWnpdVqTfYyy3g8g7chj19uNZHf4cxaYndKliczYgW9TKFMSajMONszU+49OpR7BQq38AyU0S
 K3423+y9An3TblNYVVPlhf64LXsxr+JjExF47jxbOiGMsRRxTkBy8lXQBGs/BhTKXpncsyEBtfF
 x9Wyd55jA3o7Npw==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On Qualcomm SDM845 boards without a 3.5mm headset jack that still use
WCD934x for DMIC capture (such as Google Pixel 3 using only
SLIMBUS_0_TX), sdm845_dai_init() unconditionally creates a "Headset Jack"
and attaches it on capture-only SLIMBUS TX links. This starts WCD934x
MBHC on unconnected headset detection pins, triggering impedance ramp
errors, false MONO plug detection, and spurious button press interrupts.

In addition, when qcom,mbhc-buttons-vthreshold-microvolt is absent from
DT, wcd_dt_parse_mbhc_data() falls back to 500000 (microvolts) in an
array expected in millivolts, causing the programmed hardware threshold
to truncate to 0 mV and fire continuous spurious button press IRQs.

In case of need (stable), I can drop the:
 - ASoC: qcom: sdm845: Extract sdm845_jack_init() helper
 - ASoC: qcom: sdm845: Extract sdm845_slim_port_setup() helper

but due to indentation changes and stuff it was hardly reviewable
before.

After this series, I plan to send non-stable targetted property
`qcom,no-headset-jack`, which should prevent jack path to be executed.

Signed-off-by: David Heidelberg <david@ixit.cz>
---
David Heidelberg (4):
      ASoC: codecs: wcd-mbhc-v2: Fix default button threshold unit
      ASoC: qcom: sdm845: Extract sdm845_jack_init() helper
      ASoC: qcom: sdm845: Extract sdm845_slim_port_setup() helper
      ASoC: qcom: sdm845: Only attach headset jack on RX DAI links

 sound/soc/codecs/wcd-mbhc-v2.c |   2 +-
 sound/soc/qcom/sdm845.c        | 143 +++++++++++++++++++++++++++--------------
 2 files changed, 96 insertions(+), 49 deletions(-)
---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261213-wcd-mbhc-no-jack-994297c91cee

Best regards,
--  
David Heidelberg <david@ixit.cz>

