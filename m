From: Anatoliy Oleinikov <admin@wizle.tech>
Subject: [PATCH v7 0/2] watchdog: gpio: Support reset-enable GPIOs
Date: Fri, 01 Jan 2027 22:04:55 +0000
Message-Id: <20270101-gpio-wdt-enable-gpios-v7-0-9c1e3c7b6673@wizle.tech>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAcjOGsC/43OyU7DMBQF0F+pssbI89AV/4FYeHhujKqkik1Sq
 PLvOGETFEXg3bX9zruPJsOQIDfn06MZYEw59V0N6unU+NZ2F0Ap1NxQTCWhhKDLLfVoCgVBZ90
 V1pxRxJhw6onWHDd19jZATPfVfX37yfnDvYMvC7b8cDYDcoPtfLtcTbb4NvQX1MG9LO9tyqUfP
 tdiI1mcvzqMBGEknYhRiCgcDi9T+rrCc4G6Yikx0n8xtDIESwpEknrEjmFbhh0xrDIOAhbRaGu
 43zF8y4gjhldGSx48E0xawneM2DBUHTGiMsFYHA3RFJTeMXLLmCNGVkZZFpxQihrFfjHzPH8DW
 jQMt1ACAAA=
X-Change-ID: 20261211-gpio-wdt-enable-gpios-f00142c18840
To: Wim Van Sebroeck <wim@linux-watchdog.org>, 
 Guenter Roeck <linux@roeck-us.net>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Robert Marko <robert.marko@sartura.hr>
Cc: linux-watchdog@vger.kernel.org, devicetree@vger.kernel.org, 
 Bartosz Golaszewski <brgl@kernel.org>, 
 Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>, 
 Anatoliy Oleinikov <admin@wizle.tech>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798841164; l=5819;
 i=admin@wizle.tech; s=20261202; h=from:subject:message-id;
 bh=tqmKi8BJfF2rWdFqBXTurJbbbeVVk17PzQ939JrIzVc=;
 b=JNesIyC6KddnfF2UV27fvfBl9Ur5SR+7RoLNScJjArlB29kJaOeD453cL+NfMZMr5fVopkE6j
 P4fEUqo3FU9B+GnF1LhDdOxBGxA5N+cK5iHgwCn0EFip+Lj0jJPsUF1
X-Developer-Key: i=admin@wizle.tech; a=ed25519;
 pk=hbyYTn3b70/Mc+SQK74Eisxf7NdLpEDQYKQqi8345mA=
X-Endpoint-Received: by B4 Relay for admin@wizle.tech/20261202 with auth_id=1720
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Some boards gate the reset output of a GPIO-fed watchdog with GPIOs: the
watchdog resets the system only while those lines are asserted. They must
stay deasserted until the watchdog is fed, which rules out a gpio-hog.

This series adds reset-enable-gpios to linux,wdt-gpio. The driver asserts
them once the watchdog is fed and deasserts them before it stops. An
enable GPIO was proposed for this binding in 2015 [1], without a
follow-up.

The board that needs it is the TP-Link SG2218 switch (RTL8382M): its
TPV706 resets the board only while two active-low lines are asserted. The
OpenWrt support for the board carries these patches [2].

v4 was tested on the SG2218, on a 6.18 backport: booting, rebooting,
unbinding the driver and a kernel panic with always-running, and opening
and closing the device without it (including a 1 s timeout where only
user space feeds the watchdog).

[1] https://patchwork.ozlabs.org/patch/501465/
[2] https://github.com/openwrt/openwrt/pull/27401

Changes in v7:
- If stop() cannot deassert all reset-enable lines, leave the next feed to
  the worker of the core. The direct feed of v6 ignored the minimum
  interval between two feeds (Sashiko)
- Let stop() do nothing if the watchdog is already stopped, as the reboot
  notifier may race with closing the device (Sashiko)
- If the registration fails, deassert the reset-enable lines if they were
  asserted, and also disable a watchdog that user space has started
  (Sashiko)
- Add the Reviewed-by of Krzysztof Kozlowski to patch 1, given for v5 and
  missed in v6
- Link to v6: https://lore.kernel.org/linux-watchdog/20261229-gpio-wdt-enable-gpios-v6-0-7a3db5772973@wizle.tech/

Changes in v6:
- If stop() cannot deassert all reset-enable lines, log the error, feed
  the watchdog, set WDOG_HW_RUNNING and return 0 instead of the error.
  watchdog_stop() clears WDOG_HW_RUNNING before it calls stop(), and
  clears WDOG_ACTIVE and updates its worker only if stop() returns 0, so
  with v5 the core fed the watchdog only until its timeout expired, and
  the system was reset. Found in the review of the OpenWrt backport [2]
- Link to v5: https://lore.kernel.org/linux-watchdog/20261227-gpio-wdt-enable-gpios-v5-0-d9a0f9182e78@wizle.tech/

Changes in v5:
- Rename enable-gpios to reset-enable-gpios, as its meaning differs from
  the common enable-gpios, and drop the change to
  gpio-consumer-common.yaml (Rob Herring)
- Drop the Assisted-by trailers (Guenter Roeck)
- If start() cannot assert all reset-enable lines, deassert those already
  asserted, disable the watchdog and leave it stopped. Set WDOG_HW_RUNNING
  only in probe(), so that a failed start() does not leave it set
  (Sashiko, Guenter Roeck)
- If stop() cannot deassert all reset-enable lines, let the next ping
  assert all of them again (Sashiko, Guenter Roeck)
- Check the errors of the GPIO calls that feed the watchdog: a failed feed
  is returned from start(), ping() and probe(), does not assert the
  reset-enable lines and does not flip the saved level (Sashiko, Guenter
  Roeck)
- Disable a watchdog started in probe() if its registration fails
- Mark a watchdog taken over from the bootloader as running, once its GPIO
  is an output; otherwise ping() would skip it
- Link to v4: https://lore.kernel.org/linux-watchdog/20261215-gpio-wdt-enable-gpios-v4-0-864dc3536a14@wizle.tech/

Changes in v4:
- gpio_wdt: assert the enable lines in start(), after the first feed,
  so a watchdog that user space starts is armed even when the core does
  not ping it, as with a timeout of 1 s (Sashiko)
- gpio_wdt: keep enabling a watchdog that runs from probe on with the
  first ping of the core, as its registration may be deferred; with
  handle_boot_enabled=0 that happens when user space opens it
- gpio_wdt: track the enable state, so that pings stop driving the
  lines once they are asserted (Sashiko)
- gpio_wdt: get the enable lines as they are for an always-running
  watchdog (Sashiko)
- Tested again on the SG2218 on a 6.18 backport: with always-running,
  and with a test devicetree that leaves only user space to feed the
  watchdog, with a timeout of 1 s
- Link to v3: https://patch.msgid.link/20261213-gpio-wdt-enable-gpios-v3-0-bed05f98a94c@wizle.tech

Changes in v3:
- gpio_wdt: enable the watchdog from the pings of the core only, so not
  before the core feeds it, e.g. ahead of a deferred registration
- gpio_wdt: serialise the operations with a lock, and neither feed nor
  enable the watchdog after a stop, which the reboot notifier runs
  without the lock of the core
- gpio_wdt: keep the enable state of a watchdog taken over from the
  bootloader
- gpio_wdt: fail stop() if the enable lines cannot be deasserted
- Tested on a 6.18 backport on the SG2218, with and without
  always-running; taking over a running watchdog is build-tested only,
  6.18 has no such path
- Link to v2: https://patch.msgid.link/20261211-gpio-wdt-enable-gpios-v2-0-1062e1611115@wizle.tech

Changes in v2:
- dt-bindings: allow two enable-gpios for linux,wdt-gpio in the common
  GPIO consumer schema, which allows one, and use them in the example
- Link to v1: https://patch.msgid.link/20261211-gpio-wdt-enable-gpios-v1-0-6b5ff55f5b0d@wizle.tech

---
Anatoliy Oleinikov (2):
      dt-bindings: watchdog: gpio: Describe reset-enable GPIOs
      watchdog: gpio: Support reset-enable GPIOs

 .../bindings/watchdog/linux,wdt-gpio.yaml          |   9 ++
 drivers/watchdog/gpio_wdt.c                        | 180 +++++++++++++++++++--
 2 files changed, 173 insertions(+), 16 deletions(-)
---
base-commit: 679a863b3e2f20e25e510d628fc27b610d618517
change-id: 20261211-gpio-wdt-enable-gpios-f00142c18840

Best regards,
--  
Anatoliy Oleinikov <admin@wizle.tech>

