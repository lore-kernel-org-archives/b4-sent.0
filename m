From: Alexandru Marc Serdeliuc <serdeliuk@yahoo.com>
Subject: [PATCH 0/3] platform: arm64: Add an EC driver for the ASUS Zenbook
 A14 (Snapdragon X1)
Date: Wed, 16 Dec 2026 12:37:01 +0100
Message-Id: <20261216-b4-asus-hamoa-ec-v1-0-54a0ac6944de@yahoo.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAN13ImsC/x3MSQqAMAxA0atI1gZsHFCvIi5qTTULBxoUQXp3i
 8u3+P8F5SCs0GcvBL5F5dgTTJ6BW+2+MMqcDFRQY8g0OFVo9VJc7XZYZIc0tx2V5OuJHKTsDOz
 l+ZfDGOMH94wk1mIAAAA=
X-Change-ID: 20261216-b4-asus-hamoa-ec-2d89232f5b2c
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>, 
 Bryan O'Donoghue <bryan.odonoghue@linaro.org>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: platform-driver-x86@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 Alexandru Marc Serdeliuc <serdeliuk@yahoo.com>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797421021; l=2362;
 i=serdeliuk@yahoo.com; s=20240326; h=from:subject:message-id;
 bh=Etd70JXU8KPPIpkk6EgU2+gmdy8AxmY8OwSIdwabvzc=;
 b=Wa4rhgRTADfi3JyImfva+JsnzRTQu2z9sk3doZfQjwRK28dC7mdo9hAETDO8iTSzbupwgoOLk
 oP9DYer1Md5BVVSBuCuN6U6FH+BsHqq2wI/RkSxAkDbhFLeeXvhVGUO
X-Developer-Key: i=serdeliuk@yahoo.com; a=ed25519;
 pk=aWyveUE11qfDOOlRIFayXukrNn39BvZ9k9uq94dAsgY=
X-Endpoint-Received: by B4 Relay for serdeliuk@yahoo.com/20240326 with auth_id=147
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Zenbook A14 UX3407QA (Snapdragon X1, Purwa) has an ITE embedded
controller with ASUS firmware at 0x5b on i2c5. This series adds a
binding, a small driver and the DT node for it. For now the driver only
does the keyboard backlight.

Konrad suggested on the hid-asus thread to set the backlight through
asus-glymur-ec, as on the Snapdragon X2 Zenbooks. I tested that here. The
backlight commands at 0x5b work, but this EC has nothing at 0x76. Nothing
answers on that address, and the asus-glymur-ec and qcom-hamoa-ec reads
sent to 0x5b return only 0xff. On the X2 models the EC node sits at 0x76
with 0x5b as a sub-device. Here 0x5b is the only interface, so the node
is at 0x5b and it gets its own binding and driver. The mailbox access and
the backlight commands are taken from asus-glymur-ec.

Fn+F4 comes from the keyboard as KEY_KBDILLUMTOGGLE. The driver steps
through four levels on that key and reports the change with
LED_BRIGHT_HW_CHANGED, so the desktop shows the new level.

The keys are handled by hid-asus, sent separately:
https://lore.kernel.org/all/20261215-b4-hid-asus-a14-v3-1-ed33a645a3c8@yahoo.com/

The driver is named after the platform (Hamoa), while the compatible
names the only laptop I could test. The UX3407RA (X1E80100) likely has
the same EC, but I have no way to test it, so it is not added.

Tested on my UX3407QA with GNOME, including suspend and resume.

Signed-off-by: Alexandru Marc Serdeliuc <serdeliuk@yahoo.com>
---
Alexandru Marc Serdeliuc (3):
      dt-bindings: embedded-controller: Add ASUS Zenbook A14 UX3407QA EC
      platform: arm64: Add a driver for the EC of the ASUS Zenbook A14 UX3407QA
      arm64: dts: qcom: x1p42100-asus-zenbook-a14: Add the embedded controller

 .../asus,zenbook-a14-ux3407qa-ec.yaml              |  53 ++++
 MAINTAINERS                                        |   7 +
 .../boot/dts/qcom/x1p42100-asus-zenbook-a14.dtsi   |   7 +
 drivers/platform/arm64/Kconfig                     |  15 +
 drivers/platform/arm64/Makefile                    |   1 +
 drivers/platform/arm64/asus-hamoa-ec.c             | 322 +++++++++++++++++++++
 6 files changed, 405 insertions(+)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261216-b4-asus-hamoa-ec-2d89232f5b2c

Best regards,
-- 
Alexandru Marc Serdeliuc <serdeliuk@yahoo.com>

