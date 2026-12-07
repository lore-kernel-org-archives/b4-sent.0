From: Aurelie Fontaine <aurelie.fontaine@tdk.com>
Subject: [PATCH 0/6] iio: magnetometer: add ICT-1531x driver
Date: Mon, 07 Dec 2026 15:17:08 +0100
Message-Id: <20261207-iio-mag-ict1531x-v1-0-e64942d73e49@tdk.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAOW/FmsC/yXMywqEMAxA0V+RrA2Y+oL5FXHRxqgRfNCqCOK/2
 5lZnsW9NwTxKgE+yQ1eTg26LhGUJsCjXQZB7aLBZKYiohpVV5ztgMo7lTldaGxRcOVcaYkhZpu
 XXq/fsmn/DoebhPfvB57nBeks3l90AAAA
X-Change-ID: 20261117-iio-mag-ict1531x-2a44c6bb5a1c
To: Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-iio@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Aurelie Fontaine <aurelie.fontaine@tdk.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796653037; l=1885;
 i=aurelie.fontaine@tdk.com; s=20261207; h=from:subject:message-id;
 bh=Qwv4SyfCW356GGn1gxRBapOY31u19hwymXQIsNBIZpQ=;
 b=OYiLU75vq3GvL4o29Z3gSmkYyPQI6j91fqi53YOjnlGMcm6pnkwi0rdar/C0j8tT+X3rL/79Q
 ehkaszUGZ6qCqdEqjGUA64XhInc5lFen2dwZzBO8yOt+SXmeGmTrr+p
X-Developer-Key: i=aurelie.fontaine@tdk.com; a=ed25519;
 pk=pv0WyxZm5hYkO8AL1UtIgOYL7E6rg8MOBfqHD+5ItyM=
X-Endpoint-Received: by B4 Relay for aurelie.fontaine@tdk.com/20261207 with auth_id=1776
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds an IIO driver for the TDK-Invensense ICT-15312 and
ICT-15318 3-axis magnetometer, connected over I2C, with device tree
binding and documentation.

The device exposes raw X/Y/Z magnetic field readings and supports
configurable output mode. The driver uses the standard IIO magnetometer
channels and the triggered buffer for sampling.

Patches:
	dt-bindings: iio: magnetometer: add TDK-Invensense ICT-1531x
	iio: magnetometer: add ICT-1531x driver
	iio: magnetometer: ict1531x: :add pulsed mode and sampling
frequency attribute
	iio: magnetometer: add PM suspend
	Documentation: ABI: testing: add ICT-1531x sysfs attribute for
magnetic reset
	iio: magnetometer: ict1531x: add magnetic reset

Testing:
- Tested on i.MX 93 QSB board with the chip on I2C bus reading values.

Signed-off-by: Aurelie Fontaine <aurelie.fontaine@tdk.com>
---
Aurelie Fontaine (6):
      dt-bindings: iio: magnetometer: add TDK-Invensense ICT-1531x
      iio: magnetometer: add ICT-1531x driver
      iio: magnetometer: ict1531x: :add pulsed mode and sampling frequency  attribute
      iio: magnetometer: add PM suspend
      Documentation: ABI: testing: add ICT-1531x sysfs attribute for magnetic reset
      iio: magnetometer: ict1531x: add magnetic reset

 Documentation/ABI/testing/sysfs-bus-iio-ict1531x   |  11 +
 .../iio/magnetometer/invensense,ict15318.yaml      |  58 ++
 MAINTAINERS                                        |   9 +
 drivers/iio/magnetometer/Kconfig                   |  16 +
 drivers/iio/magnetometer/Makefile                  |   2 +
 drivers/iio/magnetometer/ict1531x.c                | 654 +++++++++++++++++++++
 6 files changed, 750 insertions(+)
---
base-commit: 94921bc9eb214f838481faa847cda5c42e486013
change-id: 20261117-iio-mag-ict1531x-2a44c6bb5a1c

Best regards,
--  
Aurelie Fontaine <aurelie.fontaine@tdk.com>

