From: Tim Tang <tim_tang@lecomputing.com>
Date: Fri, 18 Dec 2026 10:13:22 +0800
Subject: [PATCH] gpio: dwapb: Use chained IRQs for ACPI devices with
 several interrupts
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-gpio-v1-1-4f5d7152e65a@lecomputing.com>
X-B4-Tracking: v=1; b=H4sIAMGWJGsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDI0NT3fSCzHzdVEuTpCQjE5MkU0MLJaDSgqLUtMwKsDHRsRB+cWlSVmp
 yCUivUm0tAP40lCZoAAAA
X-Change-ID: 20261215-gpio-e94bb244b518
To: Hoan Tran <hoan@os.amperecomputing.com>, 
 Linus Walleij <linusw@kernel.org>, Bartosz Golaszewski <brgl@kernel.org>
Cc: Lumin_Liu@lecomputing.com, braden_zhang@lecomputing.com, 
 linux-gpio@vger.kernel.org, andriy.shevchenko@linux.intel.com, 
 Tim Tang <tim_tang@lecomputing.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797560006; l=2475;
 i=tim_tang@lecomputing.com; s=20261218; h=from:subject:message-id;
 bh=Brwc/2auhmqaKNMMcmTzvieXXDyk40CedOEiw7D4CqM=;
 b=jrmmjgrqDrH9FqwDZpmzHRtP+zGJWZw2e8eqmTs9863gsJg5BTK6lkA1BrB9v7mRUGhq7buAS
 v3EBxYQnW70CdAR/8TqfckUBmGE5LsvR9MUdd79coy1DvTRiLTDaCzK
X-Developer-Key: i=tim_tang@lecomputing.com; a=ed25519;
 pk=8cRLXsOY+iqiQcfsMLyppdC4MBVwET9YtVeQbApk5B4=
X-Endpoint-Received: by B4 Relay for tim_tang@lecomputing.com/20261218 with auth_id=1917
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since commit c1b291e96a6d ("gpio: dwapb: Unify ACPI enumeration checks
in get_irq() and configure_irqs()"), every ACPI-enumerated DesignWare
GPIO controller is assumed to have a single parental IRQ that may be
shared with other devices. Only the first interrupt is requested, with
IRQF_SHARED and dwapb_irq_handler_mfd(), and any other one is ignored.

This does not hold for all platforms. The DW_apb_gpio IP can be
configured with a dedicated interrupt output per Port A GPIO (see the
GPIO_INTR_IO parameter in the databook), and the firmware then
describes them as several Interrupt() resources in _CRS. The driver
already collects all of them in dwapb_get_irq(), and the non-ACPI path
installs a chained handler on each of them, but on ACPI the remaining
ones are never requested. The GPIOs behind them can be configured as
interrupt sources and gpiod_to_irq() succeeds, but their parental
interrupts are never enabled, so the events are not delivered.

Handle the interrupt as shared only when a single one is provided,
which is the case the existing comment describes. When there are
several, they are dedicated to the GPIOs, so use them as the parental
IRQs the same way as in the non-ACPI case. Platforms that provide a
single interrupt are not affected.

---
Signed-off-by: Tim Tang <tim_tang@lecomputing.com>
---
 drivers/gpio/gpio-dwapb.c | 9 +++++++--
 1 file changed, 7 insertions(+), 2 deletions(-)

diff --git a/drivers/gpio/gpio-dwapb.c b/drivers/gpio/gpio-dwapb.c
index 802088448953..e8fb4b904252 100644
--- a/drivers/gpio/gpio-dwapb.c
+++ b/drivers/gpio/gpio-dwapb.c
@@ -496,8 +496,13 @@ static void dwapb_configure_irqs(struct dwapb_gpio *gpio,
 	 * IRQ lane shared between several devices. In that case the parental
 	 * IRQ has to be handled in the shared way so to be properly delivered
 	 * to all the connected devices.
-	 */
-	if (has_acpi_companion(gpio->dev)) {
+	 *
+	 * The IP can also be configured with one interrupt per GPIO. Such
+	 * lanes are dedicated to the controller, so when more than one
+	 * parental IRQ is provided, handle them the same way as in the
+	 * non-ACPI case.
+	 * /
+	if (has_acpi_companion(gpio->dev) && pirq->nr_irqs <= 1) {
 		girq->num_parents = 0;
 		girq->parents = NULL;
 		girq->parent_handler = NULL;

---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261215-gpio-e94bb244b518

Best regards,
--  
Tim Tang <tim_tang@lecomputing.com>

