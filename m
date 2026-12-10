From: Alexander Sowarka <alexander.sowarka@linaro.org>
Subject: [PATCH 0/2] usb: misc: onboard_usb_dev: Add support for JMicron
 JMS581
Date: Thu, 10 Dec 2026 12:57:47 -0300
Message-Id: <20261210-add-jms581-dev-v1-0-26c6d085c2b0@linaro.org>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDI0MD3cSUFN2s3GJTC0PdlNQyIDZJSUm0NDZMMjJUAmoqKEpNy6wAGxg
 dW1sLAJ1D7xNgAAAA
X-Change-ID: 20261210-add-jms581-dev-de4dda931b21
To: Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Matthias Kaehlcke <mka@chromium.org>
Cc: linux-usb@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, 
 Alexander Sowarka <alexander.sowarka@linaro.org>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796918289; l=1439;
 i=alexander.sowarka@linaro.org; s=20261210; h=from:subject:message-id;
 bh=45chev9jnMD8HwXpSMCNTkj0iXJ7zg+ybBFNQeayKrg=;
 b=GyfVNNUpZ7rqh+iHZRP3LLwf6IWTjie1eWk7w7qLopKcJwCy15QEBwV8qldR0F4v2wRo4IL8r
 +NydRVrCn1GDJlKU8G/LrutaVlr7EeLN3W392G0/IC18zTq1PD+3fJJ
X-Developer-Key: i=alexander.sowarka@linaro.org; a=ed25519;
 pk=oSYh11wid4qEzMbs6O8yuMq1qKM1+nALtONn8UHAEbA=
X-Endpoint-Received: by B4 Relay for alexander.sowarka@linaro.org/20261210 with auth_id=1826
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds support for the JMicron JMS581 USB storage bridge
(VID 0x152d, PID 0x0581) to the onboard_usb_dev driver.

The device requires a single 'vdd' power supply and a 10 ms reset pulse
to come up properly when integrated onboard.

We had a board with this device integrated onboard behind an integrated
USB hub. When using the JMicron with SD-express cards, it would not
come up properly when the reset was released at the same time as the
hub. Adding it to the onboard_usb_dev driver allows us to only release
the reset after the hub is probed.

The timing of the reset pulse was tested both at boot up and with
runtime resets.

Patch 1 adds the Device Tree binding documentation.
Patch 2 adds the device match entry and platform data to the
onboard_usb_dev driver.

Signed-off-by: Alexander Sowarka <alexander.sowarka@linaro.org>
---
Alexander Sowarka (2):
      dt-bindings: usb: Add JMicron JMS581 USB storage bridge
      usb: misc: onboard_usb_dev: Add JMicron JMS581 bridge

 .../devicetree/bindings/usb/jmicron,jms581.yaml    | 55 ++++++++++++++++++++++
 drivers/usb/misc/onboard_usb_dev.c                 |  2 +
 drivers/usb/misc/onboard_usb_dev.h                 |  8 ++++
 3 files changed, 65 insertions(+)
---
base-commit: d6ed2c3c5bb60dc173b2edf38044695b6aefedd2
change-id: 20261210-add-jms581-dev-de4dda931b21

Best regards,
-- 
Alexander Sowarka <alexander.sowarka@linaro.org>

