From: Petr Hodina <petr.hodina@protonmail.com>
Date: Thu, 31 Dec 2026 20:23:18 +0100
Subject: [PATCH v3 13/14] configs: pinephone-pro-rk3399: enable the pause
 command
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-b4-pinephone-pro-defconfig-v3-13-6695bcd44f80@protonmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798744990; l=722;
 i=petr.hodina@protonmail.com; s=20260107; h=from:subject:message-id;
 bh=FxX1MHUDiLSEN0o6+eoHFDQArMzrcU0JoXRgfLEVqSU=;
 b=VeRZ2OIaR/y0qZGtVGJOuaiUDy82lJhBCjH64smRmPNo8jb8kY1l0eVGb8q7vKc3curASpL5q
 C+P8fIvGw0iCb4YEkhU9EPqJgXbFwAOjJyR7FMRrsj+fnkOr52INgTi
X-Developer-Key: i=petr.hodina@protonmail.com; a=ed25519;
 pk=3QaVc6AaAu1IsyyH86+LIOOFhD7kCws8Xhe+wwyE7Bg=
X-Endpoint-Received: by B4 Relay for petr.hodina@protonmail.com/20260107 with auth_id=594
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Enable the pause command, so that the output of a diagnostic can be read
on the screen when there is no serial console.

Signed-off-by: Petr Hodina <petr.hodina@protonmail.com>
---
 configs/pinephone-pro-rk3399_defconfig | 1 +
 1 file changed, 1 insertion(+)

diff --git a/configs/pinephone-pro-rk3399_defconfig b/configs/pinephone-pro-rk3399_defconfig
index 880c8ac07eb..54f155abefd 100644
--- a/configs/pinephone-pro-rk3399_defconfig
+++ b/configs/pinephone-pro-rk3399_defconfig
@@ -39,6 +39,7 @@ CONFIG_CMD_USB=y
 CONFIG_CMD_USB_MASS_STORAGE=y
 # CONFIG_CMD_SETEXPR is not set
 CONFIG_CMD_TIME=y
+CONFIG_CMD_PAUSE=y
 CONFIG_CMD_PMIC=y
 CONFIG_CMD_REGULATOR=y
 CONFIG_SPL_OF_CONTROL=y

-- 
2.56.1

