From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Subject: [PATCH v2 00/35] usb: typec: ucsi: glink: merge in altmode support
Date: Sat, 26 Dec 2026 15:43:32 +0200
Message-Id: <20261226-ucsi-glink-altmode-v2-0-1f61ceb72f8f@oss.qualcomm.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAITEL2sC/22PzW6DMBCEXwX53G3XBoLh1PeIOBizIavGOLUdl
 Cji3ev8STn0OLua+WauIlJgiqIrriLQwpH9nIX6KITdm3ki4DFroVBVWKGGk40M04HnHzCH5Px
 IoNrSjsOuVA1akY3HQDs+30O3fdZ7jsmHy52xyNv1GSc3/8UtEhB0i+OAqJvG2O/8NsF/+jCJf
 n0AAv2ectn0oIjBRALrnePUFTOd05czMVEQ7zvyLFQbqWQN0WqpEY6O7Ysuba3qtqGyrbrcsl/
 XPx3SDoMdAQAA
X-Change-ID: 20240408-ucsi-glink-altmode-293cdbf3270c
To: Heikki Krogerus <heikki.krogerus@linux.intel.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 RD Babiera <rdbabiera@google.com>, Benson Leung <bleung@chromium.org>, 
 Abhishek Pandit-Subedi <abhishekpandit@chromium.org>, 
 Pengyu Luo <mitltlatltl@gmail.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Bjorn Andersson <andersson@kernel.org>, Jameson Thies <jthies@google.com>, 
 Andrei Kuchynski <akuchynski@chromium.org>, 
 Tzung-Bi Shih <tzungbi@kernel.org>, Sven Peter <sven@kernel.org>, 
 Guenter Roeck <groeck@chromium.org>, Konrad Dybcio <konradybcio@kernel.org>, 
 Abel Vesa <abelvesa@kernel.org>
Cc: linux-usb@vger.kernel.org, chrome-platform@lists.linux.dev, 
 linux-kernel@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 Dmitry Baryshkov <lumag@kernel.org>, Konrad Dybcio <konradybcio@kernel.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=9345;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=H3Q7CAAkco0zVGpxrM3gE4bdOMrgzi5pLtg18WbWq4M=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrL8SLCzd2hU7OIZJglsvTUJkn8DGPKAbQ7g2K8
 qGlVDHfwbCJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCay/EiwAKCRCLPIo+Aiko
 1dmaCACo+HAqarjqz8M88MWxyEFaL8WZNSRYBd5bDIiA3VlE2IcLHSzMaQPS0Gd3zgw5jah7eUe
 b2lE81QkVSqm0OcBYFrYf4lHimAC6ftr1O9qwnMcICpLXmk/3YtjwPOVMhUX04/nQuPGdcVJfRU
 jBCoXBPCaier7pXY2g1GA5AVWP30CR+fzDp8XTDHEY7NZR8oZWh9TIfp7olEAv5+UyZAFtOgV08
 4mFOhE1Bj7v7CS7kCgoGmtaB1qGq1izFEZUhdMmTuiiSdhjL6LlWterznyay1Prb7z3CInYf9Ui
 Osr6cMRWtqPog1eDLEguIeTzAnNos7NBOZxsEHmMYPGsref7
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

PMIC GLINK platforms don't report the alternate modes through UCSI. The
firmware sends its own notifications (PAN) instead, and those are
handled by a separate pmic_glink_altmode driver, which programs the
muxes, switches and retimers on its own. It duplicates a significant
part of the USB-C stack, can race with UCSI driving the same components,
and leaves the aux-hpd-bridge unconnected to the typec_port.

Instead of moving that handling into ucsi_glink, as v1 did, this
version puts it into the UCSI core and the alternate mode drivers.
ucsi_glink only reports the state the way a UCSI PPM would, emulating
what the firmware doesn't provide from the PAN notifications: the
partner alternate modes, the CAM change, GET_CURRENT_CAM, GET_CAM_CS,
the Attention VDO, the cable properties and the USB4 partner flag. The
rest of the series makes the core and the DisplayPort and Thunderbolt
drivers follow a PPM which enters and configures the modes itself,
without alternate mode override, and configure the port for USB4.

The mode handling then lives in one place. A glue driver for a PPM with
gaps fills them in rather than carrying its own copy, and the same code
serves the PPMs implementing these parts of UCSI 2.0 natively.

This changes the behaviour for such PPMs. The core now uses GET_CAM_CS
and GET_ATTENTION_VDO with any PPM reporting UCSI 2.0 or later and the
Alternate Mode Details and GET_ATTENTION_VDO features, and follows the
modes entered by a PPM without alternate mode override. On x86 laptops
using ucsi_acpi, for example, the DisplayPort driver gets the actual
status and configuration, HPD is also reported through
drm_connector_oob_hotplug_event(), and USB4 is configured through
typec_enter_usb(). It was only tested on PMIC GLINK, where the glue
driver answers these commands, so testing on x86 hardware with UCSI 2.x
PPMs would be appreciated.

Known limitation: the firmware reports the alternate mode state only
after the notifications are enabled for the first time. Unbinding or
reloading ucsi_glink loses the state until the partner is reconnected
or the firmware is restarted, as it did with pmic_glink_altmode.

The alternate modes entered by the firmware are now set up after the
UCSI core handles the Supported CAM change, about a second after the
notification, instead of right away.

Merge strategy: since the series involves UCSI, soc/qcom and
platform/chrome drivers, I'd kindly ask to ack merging the whole
patchset through the USB tree with the proper maintainer's Acks.

The Thunderbolt / USB4 changes are largely untested and should be
reviewed / taken with the additional care.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
Changes in v2:
- Rebased on next-20261217.
- Dropped typec_altmode_set_port(), DisplayPort is now handled by the
  DisplayPort altmode driver through ucsi/displayport.c (Heikki).
- Passed the HPD state through an emulated UCSI Attention VDO.
- Emulated alternate mode details (partner modes, CAM change,
  GET_CURRENT_CAM, GET_CAM_CS) from the PAN notifications.
- Made ucsi/displayport.c follow the PPM-chosen pin assignment and the
  PPM entering or exiting the mode.
- Added DisplayPort altmode fixes: mux before HPD, reconfiguration when
  the pin assignment goes away.
- Ported the pmic_glink_altmode changes merged since v1, including
  Thunderbolt and USB4 support (untested).
- Left the USB, safe and accessory states to the UCSI core.
- Added Thunderbolt fixes for PPM-entered modes, cable plug modes and
  PPMs without alternate mode override.
- Enabled PAN notifications before registering UCSI.
- Handled PAN notifications arriving before the connectors are registered.
- Registered partner alternate modes reported after the first CAM change.
- Returned the port to USB when the PPM exits the alternate mode.
- Followed the PPM entering and exiting the Thunderbolt mode.
- Added fixes for rebinding the DisplayPort alternate mode driver and for
  binding it to an already active mode.
- Configured the mux when the Thunderbolt driver is bound to an already
  active mode.
- Balanced the module reference of the modes activated before their driver
  is bound.
- Added typec_enter_usb() and used it in tipd and cros_ec_typec.
- Made cros_typec_switch skip the modes the EC isn't asked for.
- Configured the port for USB4 in the UCSI core.
- Emulated the cable details and the USB4 partner flag from the PAN
  notifications.
- Read the cable again on a Supported CAM change.
- Honoured the USB4 partner flags reported by X1E below UCSI 2.0.
- Made UCSI_PMIC_GLINK imply the DisplayPort and Thunderbolt altmode
  drivers.
- Left the USB and safe states to the UCSI core in the gaokun driver.
- Reset the orientation on disconnect.
- Converted the message header to le32 as well.
- Dropped the dead read buffer length clamp (Konrad).
- Added the audio and debug accessory modes to the ps883x, nb7vpq904m and
  ptn36502 retimers.
- Fixed typos.
- Link to v1: https://lore.kernel.org/r/20240416-ucsi-glink-altmode-v1-0-890db00877ac@linaro.org

---
Dmitry Baryshkov (35):
      usb: typec: altmodes/displayport: set the mux before signalling HPD
      usb: typec: altmodes/displayport: don't enter a mode that is already active
      usb: typec: Balance the module reference of an active alternate mode
      usb: typec: altmodes/thunderbolt: set the mux for a mode that is already active
      usb: typec: ucsi: displayport: let a rebound driver configure the mode
      usb: typec: ucsi: gaokun: leave the USB and safe states to the UCSI core
      usb: typec: ucsi: glink: check message data sizes
      usb: typec: ucsi: glink: use le32 for message data
      usb: typec: mux: ps883x: handle the audio and debug accessory modes
      usb: typec: mux: nb7vpq904m: handle the audio and debug accessory modes
      usb: typec: mux: ptn36502: handle the audio and debug accessory modes
      platform/chrome: cros_typec_switch: skip the modes the EC isn't asked for
      usb: typec: Handle retimers in typec_set_mode()
      usb: typec: altmodes/displayport: reconfigure when the pin assignment goes away
      usb: typec: ucsi: handle the Attention VDO
      usb: typec: ucsi: displayport: follow the configuration chosen by the PPM
      usb: typec: ucsi: displayport: follow the PPM entering and exiting the mode
      usb: typec: ucsi: register partner alternate modes reported later
      usb: typec: ucsi: return to USB once the PPM exits the alternate mode
      usb: typec: ucsi: thunderbolt: acknowledge a mode entered by the PPM
      usb: typec: ucsi: thunderbolt: acknowledge the cable plug modes
      usb: typec: ucsi: thunderbolt: support PPMs without alternate mode override
      usb: typec: ucsi: thunderbolt: follow the PPM entering and exiting the mode
      usb: typec: add typec_enter_usb()
      usb: typec: tipd: use typec_enter_usb() for USB4
      platform/chrome: cros_ec_typec: use typec_enter_usb() for USB4
      usb: typec: add the Active Cable VDO 2 field accessors
      usb: typec: ucsi: use the USB4 partner flags reported by X1E
      usb: typec: ucsi: configure the port for USB4
      usb: typec: ucsi: read the cable again on a Supported CAM change
      usb: typec: ucsi: add ucsi_registered() callback
      usb: typec: ucsi: add a quirk for the alternate mode status below UCSI 2.0
      usb: typec: ucsi: glink: simplify notification handling
      usb: typec: ucsi: glink: merge pmic_glink_altmode driver
      soc: qcom: pmic-glink: drop separate altmode driver support

 drivers/platform/chrome/cros_ec_typec.c     |    4 +-
 drivers/platform/chrome/cros_typec_switch.c |    4 +
 drivers/soc/qcom/Makefile                   |    1 -
 drivers/soc/qcom/pmic_glink.c               |   16 +-
 drivers/soc/qcom/pmic_glink_altmode.c       |  764 ------------------
 drivers/usb/typec/altmodes/displayport.c    |   70 +-
 drivers/usb/typec/altmodes/thunderbolt.c    |   34 +-
 drivers/usb/typec/bus.h                     |    2 +
 drivers/usb/typec/class.c                   |   69 +-
 drivers/usb/typec/mux/nb7vpq904m.c          |    8 +-
 drivers/usb/typec/mux/ps883x.c              |    2 +
 drivers/usb/typec/mux/ptn36502.c            |    8 +-
 drivers/usb/typec/tipd/core.c               |    3 +-
 drivers/usb/typec/ucsi/Kconfig              |    2 +
 drivers/usb/typec/ucsi/displayport.c        |  255 +++++-
 drivers/usb/typec/ucsi/thunderbolt.c        |  169 +++-
 drivers/usb/typec/ucsi/ucsi.c               |  254 +++++-
 drivers/usb/typec/ucsi/ucsi.h               |   43 ++
 drivers/usb/typec/ucsi/ucsi_glink.c         | 1116 +++++++++++++++++++++++++--
 drivers/usb/typec/ucsi/ucsi_huawei_gaokun.c |    8 +-
 include/linux/usb/pd_vdo.h                  |    3 +
 include/linux/usb/typec.h                   |    1 +
 22 files changed, 1901 insertions(+), 935 deletions(-)
---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20240408-ucsi-glink-altmode-293cdbf3270c
prerequisite-change-id: 20261215-sc8180-pmic-glink-a1c52597e394:v1
prerequisite-patch-id: add39695a94c1bbe8b2571847726d23048fa6ec0
prerequisite-patch-id: c7bf70bf31c59a32375205f2350399b86821263e

Best regards,
--  
With best wishes
Dmitry

