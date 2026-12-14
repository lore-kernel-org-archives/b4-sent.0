From: Haipeng Lin <jimmie.lin@gmail.com>
Subject: [PATCH 0/2] iio: accel: Add Bosch BMA530 and BMA580 support
Date: Sun, 13 Dec 2026 22:13:27 -0500
Message-Id: <20261213-b4-bma530-v1-0-4fc743693cef@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3MQQqDMBBA0avIrDsYU9OGXkW6mMQxzqJJmYgUx
 Ls37fLB5x9QWYUrPLoDlHepUnLDcOkgrpQTo8zNYI29DdZ4DCOGF7mrQYr2Ps6OvDMeWv9WXuT
 zf03P5kCVMSjluP4OIqXfSlJOcJ5fm0iVJngAAAA=
X-Change-ID: 20261208-b4-bma530-ac274d5a8508
To: Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-iio@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Haipeng Lin <jimmie.lin@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797218028; l=1151;
 i=jimmie.lin@gmail.com; s=20261011; h=from:subject:message-id;
 bh=KfzV8joC616Grc9B9PSr3JI7SPx/sp6qMCFl2IVMHio=;
 b=LoxFO4rJ0qCpPlZQx9wkYs2R+hRyECYQ9xPvH+7KIpk1u28EndFkP2QoZmr/AF3U9Uu0L/zUT
 rrk7ata4XgEDDkQFzY0E8Yg1DiJy7APEYjvCIj+3xEcgfuZp14nllG3
X-Developer-Key: i=jimmie.lin@gmail.com; a=ed25519;
 pk=3KDRF1RQ/9A7ZUVTdRVEZnVrGltdmq1bRocsOYeXezI=
X-Endpoint-Received: by B4 Relay for jimmie.lin@gmail.com/20261011 with auth_id=1164
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a devicetree binding and an I2C IIO driver for Bosch BMA530/BMA580
accelerometer. The driver currently supports acceleration, temperature,
a mount matrix, and selectable range and output data rate via direct
reads.

Feature tested on a Motorola Moto Pad 2026 (XT2575) with BMA530 via
iio-sensor-proxy and screen rotation.

LLM was used to draft the initial version of the driver which was later
cross-checked against datasheets, and for testing on-device.

---
Haipeng Lin (2):
      dt-bindings: iio: accel: add the Bosch BMA530 and BMA580
      iio: accel: add a driver for the Bosch BMA530 and BMA580

 .../bindings/iio/accel/bosch,bma530.yaml           |  65 +++
 MAINTAINERS                                        |   7 +
 drivers/iio/accel/Kconfig                          |  11 +
 drivers/iio/accel/Makefile                         |   1 +
 drivers/iio/accel/bma530.c                         | 543 +++++++++++++++++++++
 5 files changed, 627 insertions(+)
---
base-commit: 3d5fc6629ce1a906615410a86a5410d2722693ec
change-id: 20261208-b4-bma530-ac274d5a8508

Best regards,
-- 
Haipeng Lin <jimmie.lin@gmail.com>

