From: Anatoliy Oleinikov <admin@wizle.tech>
Subject: [PATCH 0/2] watchdog: gpio: Support enable GPIOs
Date: Fri, 11 Dec 2026 14:48:50 +0000
Message-Id: <20261211-gpio-wdt-enable-gpios-v1-0-6b5ff55f5b0d@wizle.tech>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAFINHGsC/yXMzQrDIBAE4FcJe+6CSiihr1J68GejlqLBtUkg5
 N2r6fEbZuYAphKJ4TEcUGiNHHNqkLcBbNDJE0bXDEqou1RSol9ixs1VpKTNhy4zzkLIUVk5TaO
 Atl0KzXG/fp+vv/lr3mRrP+sNo5nQFJ1s6NGmqw0ue0y0VzjPH1lQZfaZAAAA
X-Change-ID: 20261211-gpio-wdt-enable-gpios-f00142c18840
To: Wim Van Sebroeck <wim@linux-watchdog.org>, 
 Guenter Roeck <linux@roeck-us.net>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Robert Marko <robert.marko@sartura.hr>
Cc: linux-watchdog@vger.kernel.org, devicetree@vger.kernel.org, 
 Anatoliy Oleinikov <admin@wizle.tech>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797000539; l=1237;
 i=admin@wizle.tech; s=20261202; h=from:subject:message-id;
 bh=8uQx5NHDHyyC7ytWkHL/H2NTYsc4DeHYgY/NKXTwvek=;
 b=w2EZQDVk1HwBMqUgtRTKgINArubI9vB91uoIIV9VK53IAtXrjNT7JRZutd3Jl3PvJJEwEKdrN
 le+es6l06D7BvThR8KNASB1ex/ZRDb+Py6jtePQPHkKVYq8xGiu1TC7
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

---
Anatoliy Oleinikov (2):
      dt-bindings: watchdog: gpio: Describe enable GPIOs
      watchdog: gpio: Support enable GPIOs

 .../bindings/watchdog/linux,wdt-gpio.yaml          |  7 ++++++
 drivers/watchdog/gpio_wdt.c                        | 29 +++++++++++++++++++++-
 2 files changed, 35 insertions(+), 1 deletion(-)
---
base-commit: e8e939d275bacdb14e0e6e4928aff8eecd782fee
change-id: 20261211-gpio-wdt-enable-gpios-f00142c18840

Best regards,
--  
Anatoliy Oleinikov <admin@wizle.tech>

