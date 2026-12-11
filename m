From: Anatoliy Oleinikov <admin@wizle.tech>
Subject: [PATCH v2 0/2] watchdog: gpio: Support enable GPIOs
Date: Fri, 11 Dec 2026 17:18:05 +0000
Message-Id: <20261211-gpio-wdt-enable-gpios-v2-0-1062e1611115@wizle.tech>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAE0wHGsC/4WOQQ6DIBBFr2JYdxogYkxXvUfjAnAQGoMGqNoa7
 16wB+jyzfx583cSMTiM5FbtJODiopt8Bn6piLbSDwiuz0w45Q3jjMEwuwnWPgF6qUY8OYKhlNV
 cs7atKcm3c0DjttP76H4cX+qJOhVZSSgZEVSQXtsyWmXStp8G8Lilsrcupim8z2ILK55/HRYGF
 BoljBHCCEX7++o+I14T5hfdcRxf7bohk+0AAAA=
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797009487; l=1572;
 i=admin@wizle.tech; s=20261202; h=from:subject:message-id;
 bh=yQi0zUbyEZO2uBSUqKnSTCp+jYFga1UkTcgqo319UV4=;
 b=kBOlykjNKB2jkYTAOQBxcS0s+X+NzD1it6oXXAq4JQwclc8iF+5HpqwBKqGhC04ohfIzsUVwO
 WIoxJddEzs3AGWEW0aUaCMqp7iEfUJ95QFeqskkSuGSiF2K29gR3ZU8
X-Developer-Key: i=admin@wizle.tech; a=ed25519;
 pk=hbyYTn3b70/Mc+SQK74Eisxf7NdLpEDQYKQqi8345mA=
X-Endpoint-Received: by B4 Relay for admin@wizle.tech/20261202 with auth_id=1720
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Some boards gate a GPIO-fed watchdog with enable lines: the watchdog
resets the system only while they are asserted. They must stay
deasserted until the watchdog is fed, which rules out a gpio-hog.

This series adds enable-gpios to linux,wdt-gpio. The driver asserts them
with the first ping and deasserts them before the watchdog stops. An
enable GPIO was proposed for this binding in 2015 [1], without a
follow-up.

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

 .../bindings/gpio/gpio-consumer-common.yaml        | 18 +++++++++++++-
 .../bindings/watchdog/linux,wdt-gpio.yaml          |  8 ++++++
 drivers/watchdog/gpio_wdt.c                        | 29 +++++++++++++++++++++-
 3 files changed, 53 insertions(+), 2 deletions(-)
---
base-commit: e8e939d275bacdb14e0e6e4928aff8eecd782fee
change-id: 20261211-gpio-wdt-enable-gpios-f00142c18840

Best regards,
--  
Anatoliy Oleinikov <admin@wizle.tech>

