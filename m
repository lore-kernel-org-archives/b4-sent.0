From: Alexandre Hamamdjian <azkali.limited@gmail.com>
Date: Sat, 19 Dec 2026 18:58:45 +0700
Subject: [PATCH] gpu: host1x: mipi: Release the clock on power down
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-tegra-mipi-clk-leak-v1-1-92b329c6a8c2@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yXMQQrCMBAF0KsMf92BTNBAcxVxkaZjHVtrSaoIp
 XcXdfk2b0PVYloRaUPRl1V7zIgkDSFf0zwoW49I8M4H8dLyqkNJfLfFOE8jT5pGdqE9BHcMknp
 BQ1iKXuz9W0/nv+uzu2levxX2/QMLkvABdwAAAA==
X-Change-ID: 20261219-tegra-mipi-clk-leak-069460561ad1
To: Thierry Reding <thierry.reding@kernel.org>, 
 Mikko Perttunen <mperttunen@nvidia.com>, David Airlie <airlied@gmail.com>, 
 Simona Vetter <simona@ffwll.ch>, Jonathan Hunter <jonathanh@nvidia.com>
Cc: Svyatoslav Ryhel <clamor95@gmail.com>, 
 Thierry Reding <treding@nvidia.com>, dri-devel@lists.freedesktop.org, 
 linux-tegra@vger.kernel.org, 
 Alexandre Hamamdjian <azkali.limited@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797681524; l=1731;
 i=azkali.limited@gmail.com; s=20261218; h=from:subject:message-id;
 bh=MJLJWDqyrfHLBtqKcLfNwrjc/L6SKJr6qSssHiICxwc=;
 b=Wpo1Np+Tp7ace9v8OnhMAMc+LnwBoau1n/FSGrkgz19+TiWialk1kh/w97i30uSjDi7uLHI7e
 Ldf8Ja2OcN8AFEuy8rsnoEiZc2XnlrjQwpYFf8vWhfoOW0Z5gsWyfbk
X-Developer-Key: i=azkali.limited@gmail.com; a=ed25519;
 pk=76CMjtryjo7+vXWLhDyPiyjTZndpMKhUlX2ATuW10t4=
X-Endpoint-Received: by B4 Relay for azkali.limited@gmail.com/20261218 with auth_id=1925
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

tegra114_mipi_power_down() enables the calibration clock to write the
pad registers and never disables it again. Every power down leaks one
enable and the clock stays on for good.

Fixes: 15372d4be7f0 ("gpu: host1x: mipi: Power down regulators when unused")
Signed-off-by: Alexandre Hamamdjian <azkali.limited@gmail.com>
---
Found on the NVIDIA SHIELD Portable (Tegra114) by watching the enable
count of the mipi-cal clock in clk_summary: it went up by one on every
panel power down. With this change it is back to 0 after boot and after
each panel off/on cycle, and the panel still comes back.

Nobody noticed so far as mipi-cal sits under clk_m on Tegra114. A
separate patch for the clock driver moves it under PLL_P_OUT3, which then
stays on because of this leak.

Tested on top of v7.4-rc7, build tested on linux-next.

I wrote the change. The Claude AI assistant spotted the growing enable
count while testing, drafted this commit message and ran the builds and
the tests on the device.
---
 drivers/gpu/host1x/tegra114-mipi.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/drivers/gpu/host1x/tegra114-mipi.c b/drivers/gpu/host1x/tegra114-mipi.c
index 49ed05d1a623..06130d453b9e 100644
--- a/drivers/gpu/host1x/tegra114-mipi.c
+++ b/drivers/gpu/host1x/tegra114-mipi.c
@@ -197,6 +197,8 @@ static int tegra114_mipi_power_down(struct tegra_mipi *mipi)
 	value |= MIPI_CAL_BIAS_PAD_PDVCLAMP;
 	tegra_mipi_writel(mipi, value, MIPI_CAL_BIAS_PAD_CFG0);
 
+	clk_disable(mipi->clk);
+
 	return 0;
 }
 

---
base-commit: 4ec6bc80cce1534fe02ad10f031a47952b7affa7
change-id: 20261219-tegra-mipi-clk-leak-069460561ad1

Best regards,
--  
Alexandre Hamamdjian <azkali.limited@gmail.com>

