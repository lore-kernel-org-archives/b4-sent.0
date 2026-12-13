From: Anatoliy Oleinikov <admin@wizle.tech>
Subject: [PATCH v3 0/2] (no cover subject)
Date: Sun, 13 Dec 2026 09:19:11 +0000
Message-Id: <20261213-gpio-wdt-enable-gpios-v3-0-bed05f98a94c@wizle.tech>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAA9jHmsC/42OTQ7CIBBGr2JYO4ZBaRpX3sO4ADq0mIYawLZqe
 nehrlzp7N78vPleLFJwFNlx82KBRhfd4DPstxtmOuVbAtdkZoKLCgUitDc3wNQkIK90TytHsJz
 jQRis6wNn+fYWyLp59Z4vH453fSWTiqxsaBUJdFDedKU1qWS6ZmjB05zKvHMxDeGxBhuxeH5lG
 BE4VFpaK6WVmjenyT172iXKL0qIUfylEVmDvBKEFeaSX5plWd54qvpbNAEAAA==
X-Change-ID: 20261211-gpio-wdt-enable-gpios-f00142c18840
To: Linus Walleij <linusw@kernel.org>, 
 Bartosz Golaszewski <brgl@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Wim Van Sebroeck <wim@linux-watchdog.org>, 
 Guenter Roeck <linux@roeck-us.net>, Robert Marko <robert.marko@sartura.hr>
Cc: Bartosz Golaszewski <brgl@bgdev.pl>, linux-gpio@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-watchdog@vger.kernel.org, 
 Anatoliy Oleinikov <admin@wizle.tech>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797153553; l=2353;
 i=admin@wizle.tech; s=20261202; h=from:subject:message-id;
 bh=tY4mSgpT/fJRmY9Ot3SyuFKVO0akV+jNMFJNQlO0wg0=;
 b=iOmHAG+JrxQ0OUN+O9OTT+JRxOvgziHrD5aDN76qKs7mlRZz30sjVbyGRrMgLFEGX6w9tOuoX
 DnxBRpdbt9YASS6OXFZbE0Atcag4LtIH6+ds7Y45ngg6bFguyuuDlHc
X-Developer-Key: i=admin@wizle.tech; a=ed25519;
 pk=hbyYTn3b70/Mc+SQK74Eisxf7NdLpEDQYKQqi8345mA=
X-Endpoint-Received: by B4 Relay for admin@wizle.tech/20261202 with auth_id=1720
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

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

watchdog: gpio: Support enable GPIOs

Some boards gate a GPIO-fed watchdog with enable lines: the watchdog
resets the system only while they are asserted. They must stay
deasserted until the watchdog is fed, which rules out a gpio-hog.

This series adds enable-gpios to linux,wdt-gpio. The driver asserts them
from the pings of the watchdog core and deasserts them before the
watchdog stops. An enable GPIO was proposed for this binding in 2015
[1], without a follow-up.

The board that needs it is the TP-Link SG2218 switch (RTL8382M): its
TPV706 resets the board only with two active-low lines asserted. The
OpenWrt support for the board carries these patches [2].

[1] https://patchwork.ozlabs.org/patch/501465/
[2] https://github.com/openwrt/openwrt/pull/27401

Changes in v2:
- dt-bindings: allow two enable-gpios for linux,wdt-gpio in the common
  GPIO consumer schema, which allows one, and use them in the example
- Link to v1: https://patch.msgid.link/20261211-gpio-wdt-enable-gpios-v1-0-6b5ff55f5b0d@wizle.tech

---
Anatoliy Oleinikov (2):
      dt-bindings: watchdog: gpio: Describe enable GPIOs
      watchdog: gpio: Support enable GPIOs

 .../bindings/gpio/gpio-consumer-common.yaml        | 18 ++++-
 .../bindings/watchdog/linux,wdt-gpio.yaml          |  8 +++
 drivers/watchdog/gpio_wdt.c                        | 76 +++++++++++++++++++---
 3 files changed, 93 insertions(+), 9 deletions(-)
---
base-commit: e8e939d275bacdb14e0e6e4928aff8eecd782fee
change-id: 20261211-gpio-wdt-enable-gpios-f00142c18840

Best regards,
--  
Anatoliy Oleinikov <admin@wizle.tech>

