From: Petr Hodina <petr.hodina@protonmail.com>
Date: Thu, 31 Dec 2026 20:23:11 +0100
Subject: [PATCH v3 06/14] configs: pinephone-pro-rk3399: enable the MIPI
 DSI display output
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-b4-pinephone-pro-defconfig-v3-6-6695bcd44f80@protonmail.com>
References: <20261231-b4-pinephone-pro-defconfig-v3-0-6695bcd44f80@protonmail.com>
In-Reply-To: <20261231-b4-pinephone-pro-defconfig-v3-0-6695bcd44f80@protonmail.com>
To: u-boot@lists.u-boot-project.org
Cc: Simon Glass <sjg@chromium.org>, 
 Philipp Tomsich <philipp.tomsich@vrull.eu>, 
 Kever Yang <kever.yang@rock-chips.com>, 
 Quentin Schulz <quentin.schulz@cherry.de>, 
 Peter Robinson <pbrobinson@gmail.com>, Tom Rini <trini@konsulko.com>, 
 Ilias Apalodimas <ilias.apalodimas@linaro.org>, Ondrej Jirman <megi@xff.cz>, 
 Petr Hodina <petr.hodina@protonmail.com>, 
 Anatolij Gustschin <ag.dev.uboot@gmail.com>, 
 David Heidelberg <david@ixit.cz>, Rudraksha Gupta <guptarud@gmail.com>, 
 Lukasz Majewski <lukma@nabladev.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798744990; l=787;
 i=petr.hodina@protonmail.com; s=20260107; h=from:subject:message-id;
 bh=deL76ifJ9uS0ZUQyUSRsXP/jCJPTYs/OPqMy+ypVaEI=;
 b=FLBZ7VWXJzSmepB68lRVjPPPT+qYvSVHswMLwrCnOgL66K61zncaFjKrrJJSAbmu9NQpkS8K7
 E3q1N5gaCxbBnnDpbiBu4gh0Rdtj+mSSlzICOteVCHDt4xsj6ph1MuW
X-Developer-Key: i=petr.hodina@protonmail.com; a=ed25519;
 pk=3QaVc6AaAu1IsyyH86+LIOOFhD7kCws8Xhe+wwyE7Bg=
X-Endpoint-Received: by B4 Relay for petr.hodina@protonmail.com/20260107 with auth_id=594
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Himax HX8394 panel of the Pinephone Pro is driven by the DW MIPI DSI
driver, which needs the D-PHY helpers and the video bridge uclass.

Signed-off-by: Petr Hodina <petr.hodina@protonmail.com>
---
 configs/pinephone-pro-rk3399_defconfig | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/configs/pinephone-pro-rk3399_defconfig b/configs/pinephone-pro-rk3399_defconfig
index 81bc6d5400d..edfaad80fc7 100644
--- a/configs/pinephone-pro-rk3399_defconfig
+++ b/configs/pinephone-pro-rk3399_defconfig
@@ -84,4 +84,8 @@ CONFIG_VIDEO=y
 CONFIG_DISPLAY=y
 CONFIG_VIDEO_ROCKCHIP=y
 CONFIG_DISPLAY_ROCKCHIP_EDP=y
+CONFIG_DISPLAY_ROCKCHIP_DW_MIPI=y
+CONFIG_VIDEO_LCD_HIMAX_HX8394=y
+CONFIG_MIPI_DPHY_HELPERS=y
+CONFIG_VIDEO_BRIDGE=y
 CONFIG_ERRNO_STR=y

-- 
2.56.1

