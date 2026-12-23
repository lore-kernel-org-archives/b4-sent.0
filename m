From: Jerome Berclaz <jerome.berclaz@proton.me>
Date: Wed, 23 Dec 2026 11:55:40 -0800
Subject: [PATCH 8/8] ARM: tegra: enable LP0 on Tegra20 and Tegra30 boards
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-tegra-lp0-v1-8-635d7889fcad@proton.me>
References: <20261223-tegra-lp0-v1-0-635d7889fcad@proton.me>
In-Reply-To: <20261223-tegra-lp0-v1-0-635d7889fcad@proton.me>
To: u-boot@lists.u-boot-project.org, Ion Agorria <ion@agorria.com>
Cc: Tom Rini <trini@konsulko.com>, 
 Ilias Apalodimas <ilias.apalodimas@linaro.org>, 
 Thierry Reding <treding@nvidia.com>, Svyatoslav Ryhel <clamor95@gmail.com>, 
 =?utf-8?q?Jonas_Schw=C3=B6bel?= <jonasschwoebel@yahoo.de>, 
 Peter Geis <pgwipeout@gmail.com>, Jerome Berclaz <jerome.berclaz@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=7258;
 i=jerome.berclaz@proton.me; s=2026-11; h=from:subject:message-id;
 bh=35FZrQFkaikQtMJ3Gxo8sntPExhfQI9Tn7q6+ALLJMo=;
 b=owGbwMvMwCVmvC9341tRgSLG02pJDNk66hURG4J+qXH2+a7Zp7f22b2P77ijdnsFfX2xZcrmL
 QfVtz+d3lHKwiDGxSArpsjC2mCYOv8EW0Ch/rxDMHNYmUCGMHBxCsBEpp5kZDjF7vl+ivJe7h+7
 Hgpc+v7Ycq5LzMQ953LcVE/WmRTklgYy/PfNn2qe9u6fQtqtKVoqiUZzlT/rSHK8L9Dt9J/Nydr
 fygMA
X-Developer-Key: i=jerome.berclaz@proton.me; a=openpgp;
 fpr=058031659FC80650712F9EC233BE6DB1ED151072
X-Endpoint-Received: by B4 Relay for jerome.berclaz@proton.me/2026-11 with auth_id=1658
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Enable TEGRA_LP0 on the Tegra20 and Tegra30 boards that have the AES
engine (BSEV) enabled, so that they can resume Linux from LP0: the warm
boot image is encrypted and signed with it. The Surface RT did not
enable its BSEV node yet, so enable it too.

Tested on a Microsoft Surface RT (Tegra30) with U-Boot started over RCM
and Linux suspending to LP0, waking by RTC alarm, power button and lid,
and on an LG P990 (Tegra20), waking by RTC alarm and power button.

Signed-off-by: Jerome Berclaz <jerome.berclaz@proton.me>
---
 arch/arm/dts/tegra30-microsoft-surface-rt.dts | 4 ++++
 configs/endeavoru_defconfig                   | 1 +
 configs/grouper_defconfig                     | 1 +
 configs/ideapad-yoga-11_defconfig             | 1 +
 configs/mot_defconfig                         | 1 +
 configs/n1_defconfig                          | 1 +
 configs/ouya_defconfig                        | 1 +
 configs/picasso_defconfig                     | 1 +
 configs/qc750_defconfig                       | 1 +
 configs/star_defconfig                        | 1 +
 configs/surface-rt_defconfig                  | 1 +
 configs/transformer_t20_defconfig             | 1 +
 configs/transformer_t30_defconfig             | 1 +
 configs/x3_t30_defconfig                      | 1 +
 14 files changed, 17 insertions(+)

diff --git a/arch/arm/dts/tegra30-microsoft-surface-rt.dts b/arch/arm/dts/tegra30-microsoft-surface-rt.dts
index 77cd79cb0..56333c361 100644
--- a/arch/arm/dts/tegra30-microsoft-surface-rt.dts
+++ b/arch/arm/dts/tegra30-microsoft-surface-rt.dts
@@ -50,6 +50,10 @@
 		};
 	};
 
+	bsev@6001b000 {
+		status = "okay";
+	};
+
 	pinmux@70000868 {
 		pinctrl-names = "default";
 		pinctrl-0 = <&state_default>;
diff --git a/configs/endeavoru_defconfig b/configs/endeavoru_defconfig
index 3d91ba7c7..2b90f16d7 100644
--- a/configs/endeavoru_defconfig
+++ b/configs/endeavoru_defconfig
@@ -12,6 +12,7 @@ CONFIG_SYS_LOAD_ADDR=0x82000000
 # CONFIG_SPL_SHARES_INIT_SP_ADDR is not set
 CONFIG_SPL_HAVE_INIT_STACK=y
 CONFIG_TEGRA30=y
+CONFIG_TEGRA_LP0=y
 CONFIG_TARGET_ENDEAVORU=y
 CONFIG_CMD_EBTUPDATE=y
 CONFIG_TEGRA_FASTBOOT_FLASH=y
diff --git a/configs/grouper_defconfig b/configs/grouper_defconfig
index c329ced0d..82241622b 100644
--- a/configs/grouper_defconfig
+++ b/configs/grouper_defconfig
@@ -12,6 +12,7 @@ CONFIG_SYS_LOAD_ADDR=0x82000000
 # CONFIG_SPL_SHARES_INIT_SP_ADDR is not set
 CONFIG_SPL_HAVE_INIT_STACK=y
 CONFIG_TEGRA30=y
+CONFIG_TEGRA_LP0=y
 CONFIG_TARGET_GROUPER=y
 CONFIG_CMD_EBTUPDATE=y
 CONFIG_TEGRA_FASTBOOT_FLASH=y
diff --git a/configs/ideapad-yoga-11_defconfig b/configs/ideapad-yoga-11_defconfig
index 7160029a6..2b18699da 100644
--- a/configs/ideapad-yoga-11_defconfig
+++ b/configs/ideapad-yoga-11_defconfig
@@ -12,6 +12,7 @@ CONFIG_SYS_LOAD_ADDR=0x82000000
 # CONFIG_SPL_SHARES_INIT_SP_ADDR is not set
 CONFIG_SPL_HAVE_INIT_STACK=y
 CONFIG_TEGRA30=y
+CONFIG_TEGRA_LP0=y
 CONFIG_TARGET_IDEAPAD_YOGA_11=y
 CONFIG_CMD_EBTUPDATE=y
 CONFIG_TEGRA_FASTBOOT_FLASH=y
diff --git a/configs/mot_defconfig b/configs/mot_defconfig
index 4c96398f1..abb39489e 100644
--- a/configs/mot_defconfig
+++ b/configs/mot_defconfig
@@ -12,6 +12,7 @@ CONFIG_SYS_LOAD_ADDR=0x2000000
 # CONFIG_SPL_SHARES_INIT_SP_ADDR is not set
 CONFIG_SPL_HAVE_INIT_STACK=y
 CONFIG_TEGRA20=y
+CONFIG_TEGRA_LP0=y
 CONFIG_TARGET_MOT=y
 CONFIG_TEGRA_ENABLE_UARTB=y
 CONFIG_CMD_EBTUPDATE=y
diff --git a/configs/n1_defconfig b/configs/n1_defconfig
index 9aa51b3ce..57cf30141 100644
--- a/configs/n1_defconfig
+++ b/configs/n1_defconfig
@@ -12,6 +12,7 @@ CONFIG_SYS_LOAD_ADDR=0x2000000
 # CONFIG_SPL_SHARES_INIT_SP_ADDR is not set
 CONFIG_SPL_HAVE_INIT_STACK=y
 CONFIG_TEGRA20=y
+CONFIG_TEGRA_LP0=y
 CONFIG_TARGET_SAMSUNG_N1=y
 CONFIG_TEGRA_ENABLE_UARTB=y
 CONFIG_CMD_EBTUPDATE=y
diff --git a/configs/ouya_defconfig b/configs/ouya_defconfig
index 5ccecee4e..d6db62f20 100644
--- a/configs/ouya_defconfig
+++ b/configs/ouya_defconfig
@@ -12,6 +12,7 @@ CONFIG_SYS_LOAD_ADDR=0x82000000
 # CONFIG_SPL_SHARES_INIT_SP_ADDR is not set
 CONFIG_SPL_HAVE_INIT_STACK=y
 CONFIG_TEGRA30=y
+CONFIG_TEGRA_LP0=y
 CONFIG_TARGET_OUYA=y
 CONFIG_TEGRA_ENABLE_UARTD=y
 CONFIG_CMD_EBTUPDATE=y
diff --git a/configs/picasso_defconfig b/configs/picasso_defconfig
index 0ae401c5a..8453ebe7e 100644
--- a/configs/picasso_defconfig
+++ b/configs/picasso_defconfig
@@ -12,6 +12,7 @@ CONFIG_SYS_LOAD_ADDR=0x2000000
 # CONFIG_SPL_SHARES_INIT_SP_ADDR is not set
 CONFIG_SPL_HAVE_INIT_STACK=y
 CONFIG_TEGRA20=y
+CONFIG_TEGRA_LP0=y
 CONFIG_TARGET_PICASSO=y
 CONFIG_TEGRA_ENABLE_UARTD=y
 CONFIG_CMD_EBTUPDATE=y
diff --git a/configs/qc750_defconfig b/configs/qc750_defconfig
index 588f6a621..8687941fb 100644
--- a/configs/qc750_defconfig
+++ b/configs/qc750_defconfig
@@ -12,6 +12,7 @@ CONFIG_SYS_LOAD_ADDR=0x82000000
 # CONFIG_SPL_SHARES_INIT_SP_ADDR is not set
 CONFIG_SPL_HAVE_INIT_STACK=y
 CONFIG_TEGRA30=y
+CONFIG_TEGRA_LP0=y
 CONFIG_TARGET_QC750=y
 CONFIG_TEGRA_ENABLE_UARTD=y
 CONFIG_CMD_EBTUPDATE=y
diff --git a/configs/star_defconfig b/configs/star_defconfig
index 04070d817..10a06437f 100644
--- a/configs/star_defconfig
+++ b/configs/star_defconfig
@@ -12,6 +12,7 @@ CONFIG_SYS_LOAD_ADDR=0x2000000
 # CONFIG_SPL_SHARES_INIT_SP_ADDR is not set
 CONFIG_SPL_HAVE_INIT_STACK=y
 CONFIG_TEGRA20=y
+CONFIG_TEGRA_LP0=y
 CONFIG_TARGET_STAR=y
 CONFIG_TEGRA_ENABLE_UARTB=y
 CONFIG_CMD_EBTUPDATE=y
diff --git a/configs/surface-rt_defconfig b/configs/surface-rt_defconfig
index 2eafcd817..77fbb34ee 100644
--- a/configs/surface-rt_defconfig
+++ b/configs/surface-rt_defconfig
@@ -12,6 +12,7 @@ CONFIG_SYS_LOAD_ADDR=0x82000000
 # CONFIG_SPL_SHARES_INIT_SP_ADDR is not set
 CONFIG_SPL_HAVE_INIT_STACK=y
 CONFIG_TEGRA30=y
+CONFIG_TEGRA_LP0=y
 CONFIG_TARGET_SURFACE_RT=y
 CONFIG_BUTTON_CMD=y
 CONFIG_BOOTDELAY=0
diff --git a/configs/transformer_t20_defconfig b/configs/transformer_t20_defconfig
index e4ece34d1..52c30f05e 100644
--- a/configs/transformer_t20_defconfig
+++ b/configs/transformer_t20_defconfig
@@ -12,6 +12,7 @@ CONFIG_SYS_LOAD_ADDR=0x2000000
 # CONFIG_SPL_SHARES_INIT_SP_ADDR is not set
 CONFIG_SPL_HAVE_INIT_STACK=y
 CONFIG_TEGRA20=y
+CONFIG_TEGRA_LP0=y
 CONFIG_TARGET_TRANSFORMER_T20=y
 CONFIG_TEGRA_ENABLE_UARTD=y
 CONFIG_CMD_EBTUPDATE=y
diff --git a/configs/transformer_t30_defconfig b/configs/transformer_t30_defconfig
index 7324a24a4..a5520c2ef 100644
--- a/configs/transformer_t30_defconfig
+++ b/configs/transformer_t30_defconfig
@@ -12,6 +12,7 @@ CONFIG_SYS_LOAD_ADDR=0x82000000
 # CONFIG_SPL_SHARES_INIT_SP_ADDR is not set
 CONFIG_SPL_HAVE_INIT_STACK=y
 CONFIG_TEGRA30=y
+CONFIG_TEGRA_LP0=y
 CONFIG_TARGET_TRANSFORMER_T30=y
 CONFIG_CMD_EBTUPDATE=y
 CONFIG_TEGRA_FASTBOOT_FLASH=y
diff --git a/configs/x3_t30_defconfig b/configs/x3_t30_defconfig
index d8123e7ec..c6ed287a5 100644
--- a/configs/x3_t30_defconfig
+++ b/configs/x3_t30_defconfig
@@ -11,6 +11,7 @@ CONFIG_SYS_LOAD_ADDR=0x82000000
 # CONFIG_SPL_SHARES_INIT_SP_ADDR is not set
 CONFIG_SPL_HAVE_INIT_STACK=y
 CONFIG_TEGRA30=y
+CONFIG_TEGRA_LP0=y
 CONFIG_TARGET_X3_T30=y
 CONFIG_TEGRA_ENABLE_UARTD=y
 CONFIG_CMD_EBTUPDATE=y

-- 
2.53.0

