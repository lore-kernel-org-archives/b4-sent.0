From: dingdang66686 <dingdang66686@gmail.com>
Subject: [PATCH RFC 0/3] media: ov5675: Support the OV5678 RGB-IR sensor
Date: Wed, 30 Dec 2026 02:29:29 +0800
Message-Id: <20261230-ov5678-v1-0-91feaab34ca3@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIyNL3fwyUzNzC10DUxMTwyRTMxPDNEMloOKCotS0zAqwQdFKQW7OSrE
 QweLSpKzU5BKQEUq1tQB4knPzbwAAAA==
X-Change-ID: 20261229-ov5678-05441b5641f1
To: linux-media@vger.kernel.org
Cc: devicetree@vger.kernel.org, Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Dan Scally <dan.scally@ideasonboard.com>, Hans de Goede <hansg@kernel.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Quentin Schulz <quentin.schulz@theobroma-systems.com>, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798568987; l=1692;
 i=dingdang66686@gmail.com; s=ov5678; h=from:subject:message-id;
 bh=jF3dRUu2czDSfQW7vK7sea6eF81aav0HojZMcrQ1pqI=;
 b=DPT9FufZ7gMIiWvb55FyFUZEwBsoW2Kkta8ACWhjdibvvrPUbUBg7Uo0SwNnDicd8keendJZ5
 sZgzMykU2UlD9/gwEbsKyp6ZQKXBzKt1qVnUUHEQXsgOEATQfgxpKEY
X-Developer-Key: i=dingdang66686@gmail.com; a=ed25519;
 pk=EQpZiCg1Nea/9BNwQR6rqssB9v/HaQ7bP4C+vk4NhBQ=
X-Endpoint-Received: by B4 Relay for dingdang66686@gmail.com/ov5678 with auth_id=2041
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Hi,

The OV5678 shares chip ID 0x5675 with the OV5675 but needs different
PLL settings and frame lengths. This series uses ACPI or Device Tree
match data to select the settings and adds OVTI5678 to the Intel IPU
bridge. Host tests confirmed unchanged OV5675 mode register sequences.

I tested the ACPI backport on a Lenovo Yoga Duet 7 (82MA) running
7.3.9-1-cachyos. RAW10 capture reached 29.86 fps at 2592x1944 and
58.61 fps at 1296x972. The local Intel HAL delivered 270 synchronized
NV12/Y16 pairs across three runs. Runtime suspend worked after each run.

On the next branch of media-committers.git, I built the sensor driver
for x86-64 and arm64 and the IPU bridge for x86-64. The binding passed
dt_binding_check.

The local pipeline uses SGRBG10 for RAW10 transport, but the sensor
has a 4x4 RGB-IR mosaic. How should V4L2 describe this pattern?

OpenAI Codex helped adapt the earlier 82MA work, add DT support,
test the shared driver and draft this series.

Thanks for your feedback.

---
dingdang66686 (3):
      media: dt-bindings: ovti,ov5675: Document OV5678
      media: i2c: ov5675: Support the OV5678 RGB-IR variant
      media: ipu-bridge: Add the OVTI5678 sensor

 .../devicetree/bindings/media/i2c/ovti,ov5675.yaml |  9 ++-
 drivers/media/i2c/Kconfig                          |  4 +-
 drivers/media/i2c/ov5675.c                         | 80 ++++++++++++++++++++--
 drivers/media/pci/intel/ipu-bridge.c               |  2 +
 4 files changed, 84 insertions(+), 11 deletions(-)
---
base-commit: fe39b5f0500489dd8ee38ba4ad149ce3d081f4fa
change-id: 20261229-ov5678-05441b5641f1

Best regards,
--  
dingdang66686 <dingdang66686@gmail.com>

