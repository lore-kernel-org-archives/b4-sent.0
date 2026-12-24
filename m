From: Erik Peterson <emcp@enser.io>
Subject: [PATCH v2 0/3] Touchscreen wakeup for the OnePlus 6 and 6T
Date: Thu, 24 Dec 2026 03:22:22 +0000
Message-Id: <20261224-b4-rmi4-wakeup-v2-0-a8e05f66d2ff@enser.io>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WPQRKCMAxFr+J0bZTGWsGV93BYtBAlOhamBcRhu
 Lstrl2+zM/LzywCeaYgzptZeBo5cOsi4HYjqsa4OwHXkQVmqKVEBKvAv1jB2zxp6OBYqFzlJ3M
 oqBZxqfN042kVXssfh8E+qOqTJSWsCQTWG1c1aZRw72jqYT2BKFOo4dC3/rPWGmWS/W0wSshAW
 q3RkjJFrS/k4lM7bkW5LMsXNONe7uIAAAA=
X-Change-ID: 20261122-b4-rmi4-wakeup-5948487a39ed
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>
Cc: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, "Jason A. Donenfeld" <Jason@zx2c4.com>, 
 Matthias Schiffer <matthias.schiffer@ew.tq-group.com>, 
 Vincent Huang <vincent.huang@tw.synaptics.com>, 
 Abel Vesa <abelvesa@kernel.org>, Casey Connolly <casey.connolly@linaro.org>, 
 Loic Poulain <loic.poulain@oss.qualcomm.com>, 
 Roman Vivchar <rva333@protonmail.com>, linux-input@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Erik Peterson <emcp@enser.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798082543; l=3322;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=trtmBuFiqdxRzumTIh74/wn0XnGvvVFVruDq5X3xXU4=;
 b=jU/dB+V3q1DcNp5GdgZ/yS6ZrEVWS1TSYTl4RzRUrdxrI2h/40gPaLEs01ftFelWMe1kK2FPJ
 ALfPghBknB6Cjb0F+PO6ZUxrdU3nUkpBLASkUgXfZ1OXywlDsZonSYz
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Synaptics touchscreen on the OnePlus 6 and 6T is meant to wake the
SoC from s2idle. The I2C core and the rmi4 driver already handle
"wakeup-source", but rmi_i2c cuts the controller's supplies in system
suspend right after it arms the wake interrupt. Unpowered, the
controller cannot report a touch, and on these phones cutting the
supplies also raises the attention interrupt, which ends every s2idle
within a few seconds.

Patch 1 lets the rmi4 binding accept "wakeup-source". Patch 2 keeps the
supplies of an rmi4 I2C device that may wake the system on in system
suspend, as edt-ft5x06 does; Loic Poulain posted the same change in
2021 and it was not applied. Patch 3 sets the property in
sdm845-oneplus-common.dtsi.

Patches 1 and 2 are for the input tree and patch 3 for the Qualcomm
tree. Patch 3 needs patch 1 for dtbs_check, and should not land before
patch 2: without it, every s2idle on these phones ends at once.

Patch 2 changes the same lines of rmi_i2c_suspend() and
rmi_i2c_resume() as Roman Vivchar's reset-gpios patch and v3 of Konrad
Dybcio's drm_panel_follower series, both pending; whichever goes second
needs a small rebase. Konrad's series turns wakeup off for a touchscreen
that follows a panel. The one on these phones does not follow a panel, so
it is not affected.

Tested on a OnePlus 6T on v7.4-rc3 with all three patches. With nobody
touching the phone, "rtcwake -m freeze -s 30" slept the full 30 seconds
with no attention interrupt (8 of 8), and "-s 600" the full 10 minutes
(11 of 11); without patch 2 it came back after 3 to 4 seconds, one
attention interrupt each time (3 of 3). Tapping the dark phone woke it
18, 100 and 413 seconds into a 10 minute sleep (3 of 3). With wakeup
disabled the supplies are cut as before and it slept the full 30 seconds
(8 of 8). Not tested on the OnePlus 6. On next-20261221,
dt_binding_check, dtbs_check and a W=1 build of rmi_i2c.c add no
warnings.

---
Changes in v2:
- Patch 2: add the Fixes tag (sashiko-bot), credit Loic Poulain's 2021
  posting, drop the code comment, say that the current drawn in suspend
  was not measured, new subject
- Patch 1: the changelog says what the hardware does, not what Linux
  does with it (Rob Herring); subject "Allow wakeup-source", as recent
  changes to this binding word it
- Patch 3: wakeup-source with the common properties, before the vendor
  ones
- Move the test results from the commit messages to this letter
- Rebase on next-20261221
- Sent under my real name; v1 went out as EMCP333
- Link to v1: https://lore.kernel.org/r/20261122-b4-rmi4-wakeup-v1-0-1b662be4a9d6@enser.io

---
Erik Peterson (3):
      dt-bindings: input: syna,rmi4: Allow wakeup-source
      Input: synaptics-rmi4 - keep supplies on in suspend if wakeup is enabled
      arm64: dts: qcom: sdm845-oneplus: Mark the touchscreen as a wakeup source

 Documentation/devicetree/bindings/input/syna,rmi4.yaml |  2 ++
 arch/arm64/boot/dts/qcom/sdm845-oneplus-common.dtsi    |  2 ++
 drivers/input/rmi4/rmi_i2c.c                           | 17 ++++++++++-------
 3 files changed, 14 insertions(+), 7 deletions(-)
---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261122-b4-rmi4-wakeup-5948487a39ed

Best regards,
--  
Erik Peterson <emcp@enser.io>

