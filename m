From: David Heidelberg <david@ixit.cz>
Date: Tue, 01 Dec 2026 11:07:03 +0100
Subject: [PATCH v5 6/9] drm/panel: s6e3ha8: Assert reset GPIO in unprepare
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-crosshatch-panel-v5-6-fe5a8c0a7fb2@ixit.cz>
References: <20261201-crosshatch-panel-v5-0-fe5a8c0a7fb2@ixit.cz>
In-Reply-To: <20261201-crosshatch-panel-v5-0-fe5a8c0a7fb2@ixit.cz>
To: Dzmitry Sankouski <dsankouski@gmail.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Jessica Zhang <jesszhan0024@gmail.com>, David Airlie <airlied@gmail.com>, 
 Simona Vetter <simona@ffwll.ch>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: Marco Mattiolo <marco.mattiolo@hotmail.it>, 
 Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, 
 Petr Vorel <petr.vorel@gmail.com>, dri-devel@lists.freedesktop.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, phone-devel@vger.kernel.org, 
 David Heidelberg <david@ixit.cz>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1177; i=david@ixit.cz;
 h=from:subject:message-id; bh=zlL15tEJkzIzc4e3ES5K+HUw2DVtOLzDE4ET2PlFvks=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrDpxDG/vAHlK4Ob37j9XSD5Eb0JODn1UTFUMoO
 cFT1JFbMQqJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCaw6cQwAKCRBgAj/E00kg
 cnWMEADR1sXrF/lrSLBjNW1O94KGVPmDWAJmVtYrLtbhpFusY15sn9Tit8YsBT0meNimA3m6lM8
 +dLUJ4Ldrh/BvMPiaXD11HCXHRWvkoRGtnkfBQc5ocZaOh0E811XvixB79wWtjd3Z4mAarQCWnc
 0XsYcuOCZXSvGH+K1lcnJWdC9kEzxbTykuJGQpr+5Z1EnG97gUlzl3YTuAiZtgKXkCVtCx4jbKY
 A/0h1BBGaKB7CS2bdEetFLeWk4wESZeXUOtI+TbsxQz8f/fYBMhsuYISOgAq7XFIhtOHaPNvPju
 V9pZfuEZxFcphbjWFYehpIm5PyJ+HcoJJ6LLSD6CualeL4E4WPDxanVJUfyq9xqrc9qoh++Z/oF
 oENUgQCIzdZgZGCM5BTq5pIH+YfJiqHDeQWIvrVFdoPFozBcdKXghKjnyhUHnVTRnozNZbUT0vA
 GI6KUEtYnyAwbdCYsLlRQQu7Wkg/7ZDVfyLyauDj7La3kJyAMC+rbnTQCtDk7TxVKIIaDflj8+k
 gU0EhucAZ4Rb+C+Ej96ycdTHFdkhGTx7RoUaM1+bYqEPJ0VSMpySE2kjd7Hgmvsa+E2qnJS72uL
 ikiU9T7eJVri9jguIUkmg53PzCweqYNNVwmUVUH4vAqNmQ1MYTQKYNP+oDqAQkLO+2l/c7mFuFR
 Yfg5rhcAD3PkMIA==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

For correct shutdown, the reset should be asserted.

Reviewed-by: Neil Armstrong <neil.armstrong@linaro.org>
Reviewed-by: Petr Vorel <petr.vorel@gmail.com>
Signed-off-by: David Heidelberg <david@ixit.cz>
---
 drivers/gpu/drm/panel/panel-samsung-s6e3ha8.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/drivers/gpu/drm/panel/panel-samsung-s6e3ha8.c b/drivers/gpu/drm/panel/panel-samsung-s6e3ha8.c
index 99290913de69a..2591b8c1a7753 100644
--- a/drivers/gpu/drm/panel/panel-samsung-s6e3ha8.c
+++ b/drivers/gpu/drm/panel/panel-samsung-s6e3ha8.c
@@ -58,16 +58,17 @@ static int s6e3ha8_get_modes(struct drm_panel *panel,
 
 	return drm_connector_helper_get_modes_fixed(connector, priv->desc->mode);
 }
 
 static int s6e3ha8_unprepare(struct drm_panel *panel)
 {
 	struct s6e3ha8 *priv = to_s6e3ha8(panel);
 
+	gpiod_set_value_cansleep(priv->reset_gpio, 1);
 	return regulator_bulk_disable(priv->desc->num_supplies, priv->supplies);
 }
 
 static void s6e3ha8_amb577px01_wqhd_reset(struct s6e3ha8 *priv)
 {
 	gpiod_set_value_cansleep(priv->reset_gpio, 0);
 	usleep_range(5000, 6000);
 	gpiod_set_value_cansleep(priv->reset_gpio, 1);

-- 
2.55.0

