From: Rudraksha Gupta <guptarud@gmail.com>
Date: Fri, 11 Dec 2026 19:35:09 -0800
Subject: [PATCH 03/10] video: rockchip: Select MIPI_DPHY_HELPERS from
 DISPLAY_ROCKCHIP_DW_MIPI
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-ppp-v1-3-5752d3cc0ed1@gmail.com>
References: <20261211-ppp-v1-0-5752d3cc0ed1@gmail.com>
In-Reply-To: <20261211-ppp-v1-0-5752d3cc0ed1@gmail.com>
To: u-boot@lists.u-boot-project.org
Cc: Lukasz Majewski <lukma@nabladev.com>, Quentin Schulz <u-boot@0leil.net>, 
 Tom Rini <trini@konsulko.com>, Anatolij Gustschin <ag.dev.uboot@gmail.com>, 
 Johan Jonker <jbx6244@gmail.com>, 
 Alper Nebi Yasak <alpernebiyasak@gmail.com>, 
 =?utf-8?q?J=C3=A9r=C3=A9mie_Dautheribes_=28Schneider_Electric=29?= <jeremie.dautheribes@bootlin.com>, 
 Marek Vasut <marex@nabladev.com>, 
 Ilias Apalodimas <ilias.apalodimas@linaro.org>, 
 Peter Robinson <pbrobinson@gmail.com>, Rudraksha Gupta <guptarud@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797046507; l=800;
 i=guptarud@gmail.com; s=20240916; h=from:subject:message-id;
 bh=BfKPDk5iIbwwVlB4qmTN1kr2xqARTPcf4vmDXyO7ya8=;
 b=VfR4fHLJZcZq0ZzI2TDJbNPeNN9/hyUGPgvRtZvVcxK4yfof6B8sgD91kbw1kL4UXtfb+I7L4
 8op0uWWRp3dAAOM3HdAAfEPhLpG9skzkaKeispwdXx2ZM+7ugh/Jt/q
X-Developer-Key: i=guptarud@gmail.com; a=ed25519;
 pk=ETrudRugWAtOpr0OhRiheQ1lXM4Kk4KGFnBySlKDi2I=
X-Endpoint-Received: by B4 Relay for guptarud@gmail.com/20240916 with auth_id=211
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

dw_mipi_dsi_rockchip calls phy_mipi_dphy_get_default_config(), which
only exists with MIPI_DPHY_HELPERS. Unless another driver happens to
select that option, the build fails to link. Select it.

Signed-off-by: Rudraksha Gupta <guptarud@gmail.com>
---
 drivers/video/rockchip/Kconfig | 1 +
 1 file changed, 1 insertion(+)

diff --git a/drivers/video/rockchip/Kconfig b/drivers/video/rockchip/Kconfig
index 41d249cb90c..ff2ec4e2721 100644
--- a/drivers/video/rockchip/Kconfig
+++ b/drivers/video/rockchip/Kconfig
@@ -74,6 +74,7 @@ config DISPLAY_ROCKCHIP_DW_MIPI
 	bool "Rockchip Designware MIPI"
 	depends on VIDEO_ROCKCHIP
 	select VIDEO_DW_MIPI_DSI
+	select MIPI_DPHY_HELPERS
 	help
 	  Select the Designware MIPI DSI controller in use on some Rockchip
 	  SOCs.

-- 
2.56.1

