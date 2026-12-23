From: Jerome Berclaz <jerome.berclaz@proton.me>
Date: Wed, 23 Dec 2026 11:55:37 -0800
Subject: [PATCH 5/8] ARM: tegra: move TEGRA_LP0 to the common Kconfig
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-tegra-lp0-v1-5-635d7889fcad@proton.me>
References: <20261223-tegra-lp0-v1-0-635d7889fcad@proton.me>
In-Reply-To: <20261223-tegra-lp0-v1-0-635d7889fcad@proton.me>
To: u-boot@lists.u-boot-project.org, Ion Agorria <ion@agorria.com>
Cc: Tom Rini <trini@konsulko.com>, 
 Ilias Apalodimas <ilias.apalodimas@linaro.org>, 
 Thierry Reding <treding@nvidia.com>, Svyatoslav Ryhel <clamor95@gmail.com>, 
 =?utf-8?q?Jonas_Schw=C3=B6bel?= <jonasschwoebel@yahoo.de>, 
 Peter Geis <pgwipeout@gmail.com>, Jerome Berclaz <jerome.berclaz@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1568;
 i=jerome.berclaz@proton.me; s=2026-11; h=from:subject:message-id;
 bh=J8KOBoGzcooj3c56nCeR2hOr1Hr8DiC5YvRMz34UCJk=;
 b=owGbwMvMwCVmvC9341tRgSLG02pJDNk66uUuGQlaxo/UElzu7PLQ7f33TmFWyTmjuitXD/wu3
 7LH0fhLRykLgxgXg6yYIgtrg2Hq/BNsAYX68w7BzGFlAhnCwMUpABNp02Nk2DdX/tqa3Qf+XQv4
 bv5KxEDhhXmbv0H0+qlzNhhf/mi6/xMjw4QN4rf5Fu1cNHluMbtm7Ol7J9al63g3n5vyclvZCbE
 9IcwA
X-Developer-Key: i=jerome.berclaz@proton.me; a=openpgp;
 fpr=058031659FC80650712F9EC233BE6DB1ED151072
X-Endpoint-Received: by B4 Relay for jerome.berclaz@proton.me/2026-11 with auth_id=1658
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

TEGRA_LP0 is a hidden Tegra20 symbol, selected by the boards. Move it to
the common Tegra Kconfig so that Tegra30 can share it, and give it a
prompt so that boards can also enable it in their defconfig. Seaboard
still selects it.

Signed-off-by: Jerome Berclaz <jerome.berclaz@proton.me>
---
 arch/arm/mach-tegra/Kconfig         | 10 ++++++++++
 arch/arm/mach-tegra/tegra20/Kconfig |  5 -----
 2 files changed, 10 insertions(+), 5 deletions(-)

diff --git a/arch/arm/mach-tegra/Kconfig b/arch/arm/mach-tegra/Kconfig
index c43192d38..240392c14 100644
--- a/arch/arm/mach-tegra/Kconfig
+++ b/arch/arm/mach-tegra/Kconfig
@@ -196,6 +196,16 @@ config TEGRA_SUPPORT_NON_SECURE
 	  Certain impossible actions will be skipped if the CPU is in NS mode,
 	  such as ARM architectural timer initialization.
 
+config TEGRA_LP0
+	bool "Tegra LP0 warm boot support"
+	depends on TEGRA20
+	select TEGRA_CLOCK_SCALING
+	select TEGRA_CRYPTO
+	help
+	  Save the SDRAM parameters in the PMC scratch registers and prepare
+	  the warm boot code, so that the boot ROM can resume Linux from LP0
+	  (deep sleep).
+
 config CI_UDC_HAS_HOSTPC
 	def_bool y
 	depends on CI_UDC && !TEGRA20
diff --git a/arch/arm/mach-tegra/tegra20/Kconfig b/arch/arm/mach-tegra/tegra20/Kconfig
index b07b5a155..9333ac421 100644
--- a/arch/arm/mach-tegra/tegra20/Kconfig
+++ b/arch/arm/mach-tegra/tegra20/Kconfig
@@ -1,10 +1,5 @@
 if TEGRA20
 
-config TEGRA_LP0
-	bool
-	select TEGRA_CLOCK_SCALING
-	select TEGRA_CRYPTO
-
 config TEGRA_PMU
 	bool
 

-- 
2.53.0

