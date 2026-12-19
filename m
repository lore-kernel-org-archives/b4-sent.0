From: Mayank Raut <msingh2127@gmail.com>
Date: Sat, 19 Dec 2026 11:05:35 +0000
Subject: [PATCH 2/2] pmdomain: amlogic: meson-secure-pwrc: Add SC2
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-sc2-pmdomain-v1-2-2f7aaddbde47@gmail.com>
References: <20261219-sc2-pmdomain-v1-0-2f7aaddbde47@gmail.com>
In-Reply-To: <20261219-sc2-pmdomain-v1-0-2f7aaddbde47@gmail.com>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>, Ulf Hansson <ulfh@kernel.org>
Cc: Kevin Hilman <khilman@baylibre.com>, 
 Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Jianxin Pan <jianxin.pan@amlogic.com>, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-amlogic@lists.infradead.org, 
 linux-kernel@vger.kernel.org, linux-pm@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797678335; l=2483;
 i=msingh2127@gmail.com; s=20261216; h=from:subject:message-id;
 bh=FdhhE8XBt5DYYSz2OFozfr1DuC3rj1WNeq+zZamldJI=;
 b=OD8Fb8ZGLJreNWbJUAeglvF92zBHKU4QYVYBYP111TQTvUSVyUkW6C35JY3rmdiyj3BXl1BBM
 kdB9kCRrWfsBfJne+KFCroG6sRtLw9WrRJiD+x3kRpTTZ2Bs3rWuBzm
X-Developer-Key: i=msingh2127@gmail.com; a=ed25519;
 pk=ovdfAebwOSneWpC4XMCc7d3WfD6+yQ/WxX4HXjHzoWc=
X-Endpoint-Received: by B4 Relay for msingh2127@gmail.com/20261216 with auth_id=1898
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the power domains of the Amlogic SC2 (S905X4) SoC. The domain list
and the always-on ethernet domain follow the Amlogic vendor kernel.

Signed-off-by: Mayank Raut <msingh2127@gmail.com>
---
 drivers/pmdomain/amlogic/meson-secure-pwrc.c | 25 +++++++++++++++++++++++++
 1 file changed, 25 insertions(+)

diff --git a/drivers/pmdomain/amlogic/meson-secure-pwrc.c b/drivers/pmdomain/amlogic/meson-secure-pwrc.c
index 53e3fa10328e..54791f728469 100644
--- a/drivers/pmdomain/amlogic/meson-secure-pwrc.c
+++ b/drivers/pmdomain/amlogic/meson-secure-pwrc.c
@@ -13,6 +13,7 @@
 #include <dt-bindings/power/meson-a1-power.h>
 #include <dt-bindings/power/amlogic,c3-pwrc.h>
 #include <dt-bindings/power/meson-s4-power.h>
+#include <dt-bindings/power/amlogic,sc2-pwrc.h>
 #include <dt-bindings/power/amlogic,t7-pwrc.h>
 #include <dt-bindings/power/amlogic,a4-pwrc.h>
 #include <dt-bindings/power/amlogic,a5-pwrc.h>
@@ -264,6 +265,21 @@ static const struct meson_secure_pwrc_domain_desc s4_pwrc_domains[] = {
 	SEC_PD(S4_AUDIO,	0),
 };
 
+static const struct meson_secure_pwrc_domain_desc sc2_pwrc_domains[] = {
+	SEC_PD(SC2_DSP,		0),
+	SEC_PD(SC2_DOS_HCODEC,	0),
+	SEC_PD(SC2_DOS_HEVC,	0),
+	SEC_PD(SC2_DOS_VDEC,	0),
+	SEC_PD(SC2_DOS_WAVE,	0),
+	SEC_PD(SC2_VPU_HDMI,	0),
+	SEC_PD(SC2_USB_COMB,	0),
+	SEC_PD(SC2_PCIE,	0),
+	SEC_PD(SC2_GE2D,	0),
+	/* ETH is for ethernet online wakeup, and should be always on */
+	SEC_PD(SC2_ETH,		GENPD_FLAG_ALWAYS_ON),
+	SEC_PD(SC2_AUDIO,	0),
+};
+
 static const struct meson_secure_pwrc_domain_desc s6_pwrc_domains[] = {
 	SEC_PD(S6_DSPA,		0),
 	SEC_PD(S6_DOS_HEVC,	0),
@@ -524,6 +540,11 @@ static const struct meson_secure_pwrc_domain_data amlogic_secure_c3_pwrc_data =
 	.count = ARRAY_SIZE(c3_pwrc_domains),
 };
 
+static const struct meson_secure_pwrc_domain_data meson_secure_sc2_pwrc_data = {
+	.domains = sc2_pwrc_domains,
+	.count = ARRAY_SIZE(sc2_pwrc_domains),
+};
+
 static const struct meson_secure_pwrc_domain_data meson_secure_s4_pwrc_data = {
 	.domains = s4_pwrc_domains,
 	.count = ARRAY_SIZE(s4_pwrc_domains),
@@ -574,6 +595,10 @@ static const struct of_device_id meson_secure_pwrc_match_table[] = {
 		.compatible = "amlogic,meson-s4-pwrc",
 		.data = &meson_secure_s4_pwrc_data,
 	},
+	{
+		.compatible = "amlogic,meson-sc2-pwrc",
+		.data = &meson_secure_sc2_pwrc_data,
+	},
 	{
 		.compatible = "amlogic,s6-pwrc",
 		.data = &amlogic_secure_s6_pwrc_data,

-- 
2.43.0

