From: David Heidelberg <david@ixit.cz>
Date: Sun, 13 Dec 2026 19:38:12 +0100
Subject: [PATCH 1/4] ASoC: codecs: wcd-mbhc-v2: Fix default button
 threshold unit
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-wcd-mbhc-no-jack-v1-1-40a3cda068d0@ixit.cz>
References: <20261213-wcd-mbhc-no-jack-v1-0-40a3cda068d0@ixit.cz>
In-Reply-To: <20261213-wcd-mbhc-no-jack-v1-0-40a3cda068d0@ixit.cz>
To: Srinivas Kandagatla <srini@kernel.org>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 phone-devel@vger.kernel.org, David Heidelberg <david@ixit.cz>, 
 stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1706; i=david@ixit.cz;
 h=from:subject:message-id; bh=+0wN+1aOe4ovJpFgLgRaefrrW267CAxEgrtoN92X2QU=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrHuYZ1rriUA/TXILXPPA3xkPRXxXyvwfv7tzit
 Qn/N9FNUwqJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCax7mGQAKCRBgAj/E00kg
 cs4oD/9otTyHvkInI2nrHIjapprAZJpOlzizxOD880ebqVzWfzaas88v2YgSInWM52OfKkL9tZg
 iy5eYMx3A6eJ0doVywEdb+XXLs1U0zT5m02BVMidKCHWPK4Ovnz5gVN5ssvblURpEOpg/agsOtb
 KLvc1wg3e06jQm0grrp+ZXCuWYbOmwHjkQyD0g5yqxJYMMdhW88UaNSGSbA6aE9FhP550tIbQVM
 YKk1FvVH8PCQpsI56chq4DUYP+jxMivn7lIENNOxTytFqIcwzJfAKKl6BC5tIAnGXW9pvddc3/R
 3TXrYKVr8+z0OSN42518mU80kLJTj/WJwuwYH0A5c8p9kXlG6/q8lmjwmj6zHT4GI4qtziTuEkW
 nJR7cIvcUopDKj9PARBoivtoU1r4YUOIZpIQFOFF8ACC8fCqlwxlfawOqlLTkmqaYjpnxjoiXTS
 IZhBwslVSXNUckqbvCD4afYUzSnY1F1WVRSeSUIj/MJsX/XbdnWkQ4a29N1W7feDP8Pb7pvFdiB
 GvL8rkQQYwPOu+uO+MsE47Jmh5QtZnCnWcMDYvKPSYBNKNhboDqvJ7g9QA3QQhiyrfrz829bffl
 eAEuEFxP1kPYEjx2fpZhg06sVQ/m4lKuibJhGEEet1zenaBAIRKs542/6idB+zhSYNXjhZUrFRV
 tKvJlrT3orCzwRg==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In wcd_dt_parse_mbhc_data(), the entries of cfg->btn_high[] are stored in
millivolts, as seen in the DT-present branch (dividing microvolts by 1000)
and in every codec's set_btn_thr callback which programs the hardware.

When qcom,mbhc-buttons-vthreshold-microvolt is absent from DT, the fallback
incorrectly assigns 500000 (microvolts) instead of 500 (millivolts). With
500000, ((500000 * 2) / 25) & 0x3F evaluates to 0x9C40 & 0x3F == 0,
programming a 0 mV button threshold and triggering spurious button press
interrupts.

Use 500 (mV) for the default fallback so the register is programmed to
500 mV (0x28) as intended.

Fixes: 0e5c9e7ff899 ("ASoC: codecs: wcd: add multi button Headset detection support")
Cc: stable@vger.kernel.org
Signed-off-by: David Heidelberg <david@ixit.cz>
---
 sound/soc/codecs/wcd-mbhc-v2.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/sound/soc/codecs/wcd-mbhc-v2.c b/sound/soc/codecs/wcd-mbhc-v2.c
index 6bd7cf1f2ffed..89046d3168db0 100644
--- a/sound/soc/codecs/wcd-mbhc-v2.c
+++ b/sound/soc/codecs/wcd-mbhc-v2.c
@@ -1485,17 +1485,17 @@ int wcd_dt_parse_mbhc_data(struct device *dev, struct wcd_mbhc_config *cfg)
 					 "qcom,mbhc-buttons-vthreshold-microvolt",
 					 &cfg->btn_high[0],
 					 WCD_MBHC_DEF_BUTTONS);
 	if (ret)
 		dev_err(dev, "missing qcom,mbhc-buttons-vthreshold-microvolt entry\n");
 
 	for (i = 0; i < WCD_MBHC_DEF_BUTTONS; i++) {
 		if (ret) /* default voltage */
-			cfg->btn_high[i] = 500000;
+			cfg->btn_high[i] = 500;
 		else
 			/* Micro to Milli Volts */
 			cfg->btn_high[i] = cfg->btn_high[i]/1000;
 	}
 
 	return 0;
 }
 EXPORT_SYMBOL(wcd_dt_parse_mbhc_data);

-- 
2.55.0

