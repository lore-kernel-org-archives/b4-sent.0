From: Tristan Dobrowney <tristan.dobrowney@ptxag.com>
Date: Sun, 20 Dec 2026 08:33:43 -0500
Subject: [PATCH RFC] spi: tegra114: use runtime PM autosuspend
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-spi-tegra114-autosuspend-v1-1-b8e09620d3e3@ptxag.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDI0NL3eKCTN2S1PSiRENDE93E0pL84tLigtS8FF3jJEtzM2OLpKREY1M
 loPaCotS0zAqw0dFKQW7OSrG1tQCchDhVbwAAAA==
X-Change-ID: 20261219-spi-tegra114-autosuspend-3b97638bba35
To: Laxman Dewangan <ldewangan@nvidia.com>, Mark Brown <broonie@kernel.org>, 
 Thierry Reding <thierry.reding@kernel.org>, 
 Jonathan Hunter <jonathanh@nvidia.com>
Cc: linux-spi@vger.kernel.org, linux-tegra@vger.kernel.org, 
 Tristan Dobrowney <tristan.dobrowney@ptxag.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797773624; l=5245;
 i=tristan.dobrowney@ptxag.com; s=20261220; h=from:subject:message-id;
 bh=0TD2qzhMTHFe4aiKoRd00RI1elVF+ihDsqSTIN6tH4Y=;
 b=0+I4VezgWkSeBM5ldPhHWfRbS4kdFycl+gLiB8mADzJiNb3B5SoLXBGfbuw9YUi1HbewgAhGC
 5dmdN+ngfPWCsdyXhR4hRNCURjyVqHMftPESQlSyqudz0sxuonJbPQN
X-Developer-Key: i=tristan.dobrowney@ptxag.com; a=ed25519;
 pk=wW/rNMOJdBlgSYI9ZG85nAjI9JW6GekQ/3mdVKI7snQ=
X-Endpoint-Received: by B4 Relay for tristan.dobrowney@ptxag.com/20261220 with auth_id=1936
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

spi-tegra114 never enables autosuspend, so the pm_runtime_put_autosuspend()
the SPI core does after each message suspends the controller straight
away, and the next message has to resume it first.

On Tegra234 with an MCP2515 CAN controller on SPI, the extra latency
overflows the MCP2515's two receive buffers under sustained 250 kbit/s
traffic. With power/control left at auto, 16.9% of 581,328 test frames
were lost. With this change, 4 of 569,040 were lost (one overflow) and
the controller did not suspend during the run. Setting
autosuspend_delay_ms to 0 brought the pre-patch loss back (16.5%).

Enable autosuspend with a 500 ms delay, as spi-tegra210-quad does, and
use pm_runtime_put_autosuspend() for the driver's own get/put pairs.

Signed-off-by: Tristan Dobrowney <tristan.dobrowney@ptxag.com>
---
I'm sending this as an RFC because there are two things I'd like to
check with you before it goes further.

1. Is suspending the controller after every message intentional? I
   couldn't find a reason for it in the driver's history. If some Tegra
   generation needs it (for clock gating or reset, say), the change
   could be limited to the SoCs that don't.

2. The delay. 500 ms copies spi-tegra210-quad. The same change, with
   300 ms, was suggested on the NVIDIA developer forum in 2023 for an
   Orin NX user who was seeing delays between SPI transfers
   (https://forums.developer.nvidia.com/t/orin-nx-spi-delay-between-transfers/265234/21).
   Is there a value you'd prefer?

Testing was done on a Tegra234 (Jetson Orin) board running NVIDIA's L4T
5.15 kernel, with this change backported. Only the MCP2515's controller
was moved to the test module, the board's other spi-tegra114 controllers
stayed on the stock driver. Three runs on the same boot with the same
traffic (250 kbit/s floods and bursts, plus another node's periodic
frames), power/control left at auto, and a second CAN controller on the
same bus as the reference. The results were:

                       frames sent   lost              MCP2515 overflows
  unpatched                581,328   98,204 (16.9%)               74,693
  patched, 500 ms          569,040        4 (1 event)                  1
  patched, delay 0         473,823   78,259 (16.5%)               57,926

During floods the unpatched controller still went through suspend and
resume many times a second, handling about 6,400 messages/s. With the
patch, runtime_suspended_time did not increase at all over the run
(+0 ms), and the controller handled about 12,600 messages/s. Setting
power/autosuspend_delay_ms to 0 brought back both the suspending and
the loss.

It still suspends when idle: with the CAN interface down, the
controller was suspended for 4,486 ms of a 5 s window, then resumed on
the next message.

On mainline it's compile-tested only (arm64 defconfig).
---
 drivers/spi/spi-tegra114.c | 13 ++++++++++---
 1 file changed, 10 insertions(+), 3 deletions(-)

diff --git a/drivers/spi/spi-tegra114.c b/drivers/spi/spi-tegra114.c
index d2a4ad8751d6..1936e4c243aa 100644
--- a/drivers/spi/spi-tegra114.c
+++ b/drivers/spi/spi-tegra114.c
@@ -141,6 +141,7 @@
 #define SPI_RX_FIFO				0x188
 #define SPI_INTR_MASK				0x18c
 #define SPI_INTR_ALL_MASK			(0x1fUL << 25)
+#define TEGRA_SPI_AUTOSUSPEND_DELAY_MS		500
 #define MAX_CHIP_SELECT				4
 #define SPI_FIFO_DEPTH				64
 #define DATA_DIR_TX				(1 << 0)
@@ -1014,7 +1015,7 @@ static int tegra_spi_setup(struct spi_device *spi)
 	tegra_spi_writel(tspi, tspi->def_command1_reg, SPI_COMMAND1);
 	spin_unlock_irqrestore(&tspi->lock, flags);
 
-	pm_runtime_put(tspi->dev);
+	pm_runtime_put_autosuspend(tspi->dev);
 	return 0;
 }
 
@@ -1438,6 +1439,12 @@ static int tegra_spi_probe(struct platform_device *pdev)
 
 	init_completion(&tspi->xfer_completion);
 
+	/*
+	 * Don't gate the clock between back-to-back messages; suspend
+	 * only once the bus has been idle for a while.
+	 */
+	pm_runtime_set_autosuspend_delay(&pdev->dev, TEGRA_SPI_AUTOSUSPEND_DELAY_MS);
+	pm_runtime_use_autosuspend(&pdev->dev);
 	pm_runtime_enable(&pdev->dev);
 	if (!pm_runtime_enabled(&pdev->dev)) {
 		ret = tegra_spi_runtime_resume(&pdev->dev);
@@ -1506,7 +1513,7 @@ static int tegra_spi_probe(struct platform_device *pdev)
 	tspi->spi_cs_timing2 = tegra_spi_readl(tspi, SPI_CS_TIMING2);
 	tspi->def_command2_reg = tegra_spi_readl(tspi, SPI_COMMAND2);
 	tspi->last_used_cs = host->num_chipselect + 1;
-	pm_runtime_put(&pdev->dev);
+	pm_runtime_put_autosuspend(&pdev->dev);
 	ret = request_threaded_irq(tspi->irq, tegra_spi_isr,
 				   tegra_spi_isr_thread, IRQF_ONESHOT,
 				   dev_name(&pdev->dev), tspi);
@@ -1577,7 +1584,7 @@ static int tegra_spi_resume(struct device *dev)
 	tegra_spi_writel(tspi, tspi->command1_reg, SPI_COMMAND1);
 	tegra_spi_writel(tspi, tspi->def_command2_reg, SPI_COMMAND2);
 	tspi->last_used_cs = host->num_chipselect + 1;
-	pm_runtime_put(dev);
+	pm_runtime_put_autosuspend(dev);
 
 	return spi_controller_resume(host);
 }

---
base-commit: 7127d054230cd6f1a73cff7a229bd3cb086f8fde
change-id: 20261219-spi-tegra114-autosuspend-3b97638bba35

Best regards,
-- 
Tristan Dobrowney <tristan.dobrowney@ptxag.com>

