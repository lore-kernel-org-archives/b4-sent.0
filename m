From: Alexandre Hamamdjian <azkali.limited@gmail.com>
Subject: [PATCH 0/2] usb: misc: onboard_usb_dev: Add the NVIDIA SHIELD
 Portable controller
Date: Sat, 19 Dec 2026 17:45:25 +0700
Message-Id: <20261219-shield-portable-controller-v1-0-3cd2ef619009@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yXMwQrCMAwA0F8JOa9gi4jtr4iHposuUtqRVBHG/
 l3U47u8DY1V2DDBhsovMekNE/gJsCy53dnJjAkwHMLJBx+dLcJ1dmvXkamyK70N7bWyunykWKh
 EOnvCCXBVvsn7l1+uf9uTHlzGd8R9/wDPApVBfgAAAA==
X-Change-ID: 20261219-shield-portable-controller-a4b9cbc9b81b
To: Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Alexandre Hamamdjian <azkali.limited@gmail.com>, 
 Matthias Kaehlcke <mka@chromium.org>
Cc: linux-tegra@vger.kernel.org, linux-usb@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797677125; l=1504;
 i=azkali.limited@gmail.com; s=20261218; h=from:subject:message-id;
 bh=WczOK/gatHs/VN2N453dhF0oQ48LJYxvQqeCCO8SBRs=;
 b=Ibku+RF06tNh0kz1bJCz0xHj2YrxWbX9st4Ks8MT6Uv00IBSFGaMpleoqPzvaYZ/tYcYaSNyV
 B86hMi8P9YED4A0Xuw6dm/NOzqSL8xhabZopOW3tW1IgJlQHedQkeVk
X-Developer-Key: i=azkali.limited@gmail.com; a=ed25519;
 pk=76CMjtryjo7+vXWLhDyPiyjTZndpMKhUlX2ATuW10t4=
X-Endpoint-Received: by B4 Relay for azkali.limited@gmail.com/20261218 with auth_id=1925
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The gamepad of the NVIDIA SHIELD Portable (Tegra114, roth) is a
microcontroller on a USB host port of the SoC, with its reset line on a
GPIO. It locked up here once and then failed to enumerate on every boot
until the reset line was pulsed by hand, since nothing drives that line
on mainline.

Patch 1 adds a binding for it, patch 2 adds it to onboard_usb_dev so it
gets a reset pulse on every boot. The roth device tree with the node will
follow through the Tegra tree.

Tested on the SHIELD Portable on top of v7.4-rc7: the controller
enumerates at boot, and rebinding the onboard_usb_dev platform device
resets it and brings it back. On linux-next the series is build tested
only.

I wrote the driver change. The binding was written by the Claude AI
assistant, which also drafted the commit messages and ran the builds and
the tests on the device; I reviewed all of it.

---
Alexandre Hamamdjian (2):
      dt-bindings: usb: Add the NVIDIA SHIELD Portable controller
      usb: misc: onboard_usb_dev: Add the NVIDIA SHIELD Portable controller

 .../usb/nvidia,shield-portable-controller.yaml     | 49 ++++++++++++++++++++++
 drivers/usb/misc/onboard_usb_dev.c                 |  2 +
 drivers/usb/misc/onboard_usb_dev.h                 |  7 ++++
 3 files changed, 58 insertions(+)
---
base-commit: 4ec6bc80cce1534fe02ad10f031a47952b7affa7
change-id: 20261219-shield-portable-controller-a4b9cbc9b81b

Best regards,
--  
Alexandre Hamamdjian <azkali.limited@gmail.com>

