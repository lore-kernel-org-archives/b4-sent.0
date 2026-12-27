From: Aaron Kling <webgeek1234@gmail.com>
Date: Sat, 26 Dec 2026 21:05:22 -0600
Subject: [PATCH v2 1/2] thermal: tegra: Account for missing sensor types
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-t210b01-thermal-v2-1-83203ec6dd89@gmail.com>
References: <20261226-t210b01-thermal-v2-0-83203ec6dd89@gmail.com>
In-Reply-To: <20261226-t210b01-thermal-v2-0-83203ec6dd89@gmail.com>
To: "Rafael J. Wysocki" <rafael@kernel.org>, 
 Daniel Lezcano <daniel.lezcano@kernel.org>, Zhang Rui <rui.zhang@intel.com>, 
 Lukasz Luba <lukasz.luba@arm.com>, 
 Thierry Reding <thierry.reding@kernel.org>, 
 Jonathan Hunter <jonathanh@nvidia.com>
Cc: linux-pm@vger.kernel.org, linux-tegra@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Mikko Perttunen <mperttunen@nvidia.com>, 
 Aaron Kling <webgeek1234@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798340722; l=1144;
 i=webgeek1234@gmail.com; s=20250217; h=from:subject:message-id;
 bh=cpUfWq/GiXmVxejaox+cSi7rhLvKhKdjVnskcMIvCDY=;
 b=fzScQYKXTzUDyGcCRl91CTHO498jbgd0CMU4uu1oScMPGDC7457dIbhzeY27FEZEI8OKTxw45
 Ej+iIdQFqeUDOMt0ARSMFj7TSogJ+tBROp/fJ0O52xBPtv974Bzqata
X-Developer-Key: i=webgeek1234@gmail.com; a=ed25519;
 pk=TQwd6q26txw7bkK7B8qtI/kcAohZc7bHHGSD7domdrU=
X-Endpoint-Received: by B4 Relay for webgeek1234@gmail.com/20250217 with auth_id=342
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

For all supported variants, the supported sensor ids are contiguous. For
the upcoming Tegra210B01 support, there is no mem sensor while gpu and
pllx do exist, causing a gap. This causes a problem in an internal zones
array that sizes the array based on the sensor count, then indexes based
on sensor id. Fix this by sizing the array for all sensor types instead
of limiting per variant.

Suggested-by: Mikko Perttunen <mperttunen@nvidia.com>
Signed-off-by: Aaron Kling <webgeek1234@gmail.com>
---
 drivers/thermal/tegra/soctherm.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/thermal/tegra/soctherm.c b/drivers/thermal/tegra/soctherm.c
index 851fd287a2be3..a67312f826fac 100644
--- a/drivers/thermal/tegra/soctherm.c
+++ b/drivers/thermal/tegra/soctherm.c
@@ -2171,7 +2171,7 @@ static int tegra_soctherm_probe(struct platform_device *pdev)
 			return err;
 	}
 
-	tegra->thermctl_tzs = devm_kzalloc_objs(&pdev->dev, z, soc->num_ttgs);
+	tegra->thermctl_tzs = devm_kzalloc_objs(&pdev->dev, z, TEGRA124_SOCTHERM_SENSOR_NUM);
 	if (!tegra->thermctl_tzs)
 		return -ENOMEM;
 

-- 
2.56.1

