From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Subject: [PATCH RFC v2 00/55] mfd: qcom-spmi-pmic: Describe SPMI PMICs with
 a single DT node
Date: Tue, 29 Dec 2026 18:16:56 +0200
Message-Id: <20261229-b4-spmi-pmic-flat-v2-0-93df25316059@oss.qualcomm.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAPncM2sC/22Q3WqEMBCFX0Vy3VlMMm7Uq0KhD9Dbskj+7GbR9
 ScqLYvv3tFK6UUvZmDCnPlOzoNFPwYfWZk82OiXEEN3p0E8Jcxe9f3DQ3A0M5GKMxcCwSDEvg1
 AZaFu9ASIqLwtilqiY6TrR1+Hz/3mO3t7fWGXn8c4m5u303btWBv9MBNxOnZ/gcTfcVzCYLsWo
 tMtmMxKmSuiKFkunP11eAjSNIcQuopYVje+6sle3Y1tFVyE1AmtnLaFQl0uctMbHT0QoA1TmSg
 Uxmam5pYLh1bnZ+elw6wmLCqVcymFcxnu37mGOHXj1x4bedncHwmpfxJaOKRgJOa51q6QhXjuY
 jwNs242+Ikau6zr+g3I5D7rjQEAAA==
X-Change-ID: 20261224-b4-spmi-pmic-flat-4447ec99f34d
To: Stephen Boyd <sboyd@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Lee Jones <lee@kernel.org>, 
 Pavel Machek <pavel@kernel.org>, Griffin Kroah-Hartman <griffin@kroah.com>, 
 Bjorn Andersson <andersson@kernel.org>, Dmitry Baryshkov <lumag@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 "Rafael J. Wysocki" <rafael@kernel.org>, Danilo Krummrich <dakr@kernel.org>, 
 Johan Hovold <johan@kernel.org>, Saravana Kannan <saravanak@kernel.org>, 
 Marek Szyprowski <m.szyprowski@samsung.com>, 
 Konrad Dybcio <konradybcio@kernel.org>, 
 Srinivas Kandagatla <srini@kernel.org>, Amit Kucheria <amitk@kernel.org>, 
 Thara Gopinath <thara.gopinath@gmail.com>, 
 Daniel Lezcano <daniel.lezcano@kernel.org>, Zhang Rui <rui.zhang@intel.com>, 
 Lukasz Luba <lukasz.luba@arm.com>, Bartosz Golaszewski <brgl@kernel.org>, 
 Linus Walleij <linusw@kernel.org>, Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, 
 Alexandre Belloni <alexandre.belloni@bootlin.com>, 
 Sebastian Reichel <sre@kernel.org>, 
 Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Wim Van Sebroeck <wim@linux-watchdog.org>, 
 Guenter Roeck <linux@roeck-us.net>, Nam Tran <trannamatk@gmail.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Bryan O'Donoghue <bryan.odonoghue@linaro.org>, 
 Heikki Krogerus <heikki.krogerus@linux.intel.com>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-kernel@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-leds@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 mfd@lists.linux.dev, driver-core@lists.linux.dev, linux-pm@vger.kernel.org, 
 linux-gpio@vger.kernel.org, linux-iio@vger.kernel.org, 
 linux-rtc@vger.kernel.org, linux-input@vger.kernel.org, 
 linux-watchdog@vger.kernel.org, linux-usb@vger.kernel.org, 
 linux-sound@vger.kernel.org, 
 Jonathan Cameron <jonathan.cameron@oss.qualcomm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=20207;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=jL7fX/OX9cf/iNkqBirk0MMQtwFROt3rGc5mAajTGZw=;
 b=owGbwMvMwMXYbdNlx6SpcZXxtFoSQ7bxXVnu7862KyzuHmfUnu04W1bhVeDbTZaOe+O4w8Wfx
 hi7nUjvZDRmYWDkYpAVU2TxKWiZGrMpOezDjqn1MINYmUCmMHBxCsBEpsdxMPQEh6RN7THZyGPe
 6D1J+cWizK3rdko/Monue5HX1qSv+PWTkKTQCc67rREawh4qITxqUgu5e5TvHZAP03x9IdpoArf
 mmpqPTF36kbv3XPH7KqXIncCgF9D5eP6Bgq//Oa52icip+p9PPWbk9DHj3YcT2178Eb18lKPyn4
 D+ycUnRS7+49nj2ss155fIhacuJ+Zqqmruv/snoTrOsndyQMhT5TwpW4EtKl9P2f1YzBkj48B3m
 u/hJ+dMlrbFsx5sYddITjqnsC55yU3fivj05x5Nvwxydp1oKjzZmTE/3TqlspRnso5geLpfw/+H
 MaJnn69VNeuPC5H5Jn0hTOKF2a4k7plvt+hu1ZyqnH4fAA==
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Each Qualcomm SPMI PMIC is described by several device nodes, one per SPMI
user ID, and by a subnode for each of its functions. The subnodes repeat
the data fixed by the PMIC type: register offsets and interrupts, with the
user ID being a part of each interrupt specifier. As a result the PMIC
can't be described in the board file in a sensible way. We have to carry
DTSI files per PMIC, or per set of PMICs if the same PMIC is used at
different user IDs, and have the boards override parts of them.

This rework has been pending since 2024. Johan Hovold described the issues
of the SPMI PMIC bindings in the cover letter of the PM8008 series [1]:
internal register offsets and interrupts being a part of DT, the user ID
being repeated in every interrupt specifier, a set of DTSI files being
required to work around that and PMICs with two user IDs being modelled as
two separate devices. That series moved PM8008, which is an I2C PMIC, to a
single node with only the board-specific data and suggested doing the same
for the SPMI PMICs, but the SPMI part was never followed up.

Do that now, using RB5 (PM8150, PM8150B and PM8150L), SC8180X Primus (two
PMC8180 and PMC8180C, compatible with PM8150 and PM8150C), RB3 Gen 2
(PMK8350, PM7325, PM8350C and PM7250B), RB2 (PM6125 and PMI632) and DB410c
(PM8916) as examples. The PMIC node lists all its user IDs in the reg
property, the register offsets and interrupts are known by the driver. The
PMICs of RB5, Primus, RB3 Gen 2 and RB2 are described in the board files.
PM8916 is described in the file with the regulators common to the MSM8916
boards.

PM8916 was added to cover an older PMIC with different functions: it has a
different ADC, MPPs next to the GPIOs, an audio codec on the second user ID
and a watchdog. The PMIC node is the GPIO and pin controller for both the
GPIOs and the MPPs: the lines are numbered with the GPIOs first, followed
by the MPPs, gpio-ranges covers both kinds and the pin states of either
kind are in the pinctrl subnode. There is no MPP subnode, so the line
numbers of the MPPs differ from the existing bindings. For this the GPIO
and MPP pin control drivers are merged. The MPP driver was a copy of the
GPIO one, which had missed several fixes; these are applied to it first.
The charger, BMS, USB detection and vibrator are not converted, so boards
using them can not be switched yet. For this reason msm8916-pm8916.dtsi,
which now uses the new bindings, is accompanied by a legacy version, used
by all MSM8916 boards except DB410c. Boards which are added in the meantime
have to include the latter.

RB3 Gen 2 was added to cover the PMICs using just one user ID and the LPG
which keeps its data in SDAM. The flash LED controller of PM8350C is not
converted, the board doesn't use it. RB2 was added to cover the LPG which
uses just one SDAM module and PBS. The charger and the vibrator of PMI632
are not converted, so boards using the latter can not be switched yet.

SMB2351 and PMK8002 on Primus keep using the existing bindings for now.

The regulators controlled via SPMI are not covered either, none of the
converted boards use them. They will follow the PM8008 model: a regulators
subnode without a compatible, with the supplies being specified in the PMIC
node.

The older SSBI PMICs (PM8018, PM8058, PM8821 and PM8921) can follow the
same model later. They are not a part of this series. The main difference
is that the SSBI PMIC is an interrupt controller on its own, so its
internal interrupts will need a separate IRQ domain, like it is done for
PM8008.

Functions are platform devices created by the PMIC driver. They use the
subnode with their configuration, if there is any, or share the PMIC node
otherwise. Functions which do not need any board data (RTC and watchdog)
are registered unless they are disabled in DT, the PBS of PMI632 is always
registered, all others require a property or a subnode. The series also
fixes the temperature alarm of PM8008, which had no driver.

This affects the device links created by fw_devlink. Consumers of a
function having a subnode, e.g. of a regulator or an ADC, are linked to the
device of that function, as before. Consumers of a function sharing the
PMIC node, e.g. of a GPIO, are linked to the PMIC, like it is done for
PM8008. They still do not probe before the PMIC, but unbinding just the
GPIO driver no longer unbinds them. The temperature alarm also shares the
PMIC node, so there is no link between it and the ADC providing the die
temperature. If the ADC is not available yet, the driver defers its probe.
For the same reason functions which use resources provided by other devices
should have a subnode, otherwise the whole PMIC has to wait for those
devices. The temperature alarm of PM7325 is an exception: it uses the ADC
of PMK8350, so PM7325 and the users of its GPIOs probe after that ADC.

A PMIC can have several SDAM modules, each having 128 bytes of memory in
its own register block. The existing bindings use a device per module and
the register offsets for the cells. The PMIC node has a single nvram
subnode instead, providing the memory of all modules as a contiguous space
of 128-byte pages. The LPG of some PMICs keeps its data and the LUT in SDAM
and has to start the PBS sequence using the registers next to the memory.
It gets the modules from the NVMEM cells covering the corresponding pages
and uses a function provided by the SDAM driver to control the trigger.
PMI632 uses PBS instead. It has nothing specific to the board, so it is not
described in the DT and the LPG uses the PBS of the same PMIC. The cells
have different offsets now, so on RB3 Gen 2 the name of the reboot reason
cell in sysfs changes. The LPG code for the existing DTs still accesses
these registers via NVMEM, so the series depends on the fix for the size of
the SDAM device [2].

The existing bindings describe the thermal monitoring function (ADC_TM)
with an adc-tm subnode, which repeats the settings of each monitored ADC
channel and identifies it to the thermal zones by the index of a
monitoring slot. In the new bindings the monitored ADC channels are marked
with qcom,adc-tm, as it is done for ADC5 Gen3, and the thermal zones use
the ADC channel numbers. The ADC_TM function shares the ADC node, its
driver assigns the slots and gets the IIO channels using a new helper,
which takes the provider node and the channel number.

The function drivers get their match data with platform_get_match_data(),
added by Fabio Forni's series [3], which the series depends on as well.

Existing DTs continue to work. PMIC compatibles do not change, except for
PMC8180 and PMC8180C gaining fallbacks. The driver recognises the new
bindings by the PMIC node having no #address-cells and listing all user IDs
in the reg property. The existing nodes for the second user ID of PM6125,
PMC8180C, PMP8074 and PMS405 have no #address-cells either, but they have
just one reg entry. For the PMICs with one user ID the lack of

PMICs of that kind have this property.

The series starts with the fixes and cleanups of the MPP driver, followed
by the bindings, the driver core and MFD core changes and the helper, the
function drivers including the merged GPIO and MPP driver, the PMIC drivers
and finally the DTs.

Merge order: the MPP and gpiolib patches at the start can be applied
independently of the rest. The function drivers depend on the
platform_get_match_data() series [3] and the "soc: qcom: spmi-pmic" patch.
The last LPG patch depends on the NVMEM ones, the adc-tm5 one on the IIO
one. The PM8008 patch has to be merged after the driver core, MFD core and
temp-alarm ones: the temperature alarm shares the device node of PM8008,
but has to get its own interrupt rather than the one of the PMIC. The RB5,
Primus, RB3 Gen 2, RB2 and DB410c conversions should land only after the
driver changes are in. A kernel without them creates none of the PMIC
functions if it is booted with a converted DT. The patch for the modalias
of configuration nodes is only required for loading the function drivers
automatically if they are built as modules.

Open questions:

- driver core: a configuration subnode without a compatible breaks
  autoloading of the module for the device using it. Is reporting the
  platform modalias for such devices, as done here, acceptable?

- pinctrl: is a single controller for the GPIOs and the MPPs the right way
  to describe the PMICs having both? Merging the drivers removes the
  pinctrl-spmi-mpp module, the MPP compatibles now load pinctrl-spmi-gpio.

- SDAM: is it fine to use a single NVMEM device for all SDAM modules of the
  PMIC, and should the NVMEM core provide a way to get the device and the
  offset of a cell? The latter is required to write a part of the cell.

- Several other PMIC DTSI files use the compatible of a different PMIC.
  They have to be fixed before converting the PMICs in question.

[1] https://lore.kernel.org/all/20240608155526.12996-1-johan+linaro@kernel.org/
[2] https://lore.kernel.org/all/20261213-qcom-sdam-v1-1-9ccdd9237454@oss.qualcomm.com/
[3] https://lore.kernel.org/all/20261221-iio_rescale_platform_ids-v3-0-e4e6dc9f15b3@redaril.me/

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
Changes in v2:
- Dropped "driver core: platform: Add platform_get_match_data()", use the
  helper from Fabio Forni's series instead (Andy)
- Merged the GPIO and MPP pin control drivers, the PMIC node is the
  controller of both with the MPPs following the GPIOs, dropped the MPP
  subnode, so that an MPP state can't be resolved to the GPIO controller
  (Sashiko)
- Added fixes for the MPP interrupts, the level of disabled MPPs and the
  direction changes, report the direction of MPPs, dropped
  gpiochip_populate_parent_fwspec_fourcell() which became unused
- Prefer the IRQ resources of a device sharing the OF node for all
  indices and for the affinity, documented the lookup order (Sashiko,
  Andy, Jonathan)
- Moved the modalias fallback from the OF core to the platform bus,
  limited to devices registered with a configuration subnode (Sashiko)
- Renamed MFD_CELL_PARENT_OF() to MFD_CELL_WITH_PARENT_OF_NODE(), share
  the node only if the parent has one, reject software nodes for such
  cells (Jonathan, Sashiko)
- nvmem_cell_device() returns the size of the cell and rejects cells it
  can't describe; LPG checks the SDAM registers against the cell (Sashiko)
- temp-alarm: use qcom_pmic_get_base(), dropped the default trigger in
  favour of the PM8008 IRQ resource flags, allow building without SPMI
  (Sashiko, Jonathan)
- pm8941-pwrkey: use the REG resources directly (Dmitry Torokhov)
- adc5, adc-tm5: one field per line in the ID tables (Jonathan)
- qcom-spmi-pmic: register a function without IRQs if they can't be
  mapped, release the mapped ones, propagate other errors, follow the
  cleanup.h conventions, select IRQ_DOMAIN (Sashiko, Jonathan)
- bindings: VBUS current limits, GPIO hogs, optional SDAM cells for PMI632,
  nvmem-cell-names required with nvmem-cells (Sashiko)
- Fixed the PM7325 commit message, added a note to the PM8150B one
  (Sashiko, Jonathan)
- SDAM: PMK8350 has 48 modules
- Dropped the adc-tm subnode, ADC channels monitored by ADC_TM are marked
  with qcom,adc-tm, as for ADC5 Gen3
- Link to v1: https://patch.msgid.link/20261227-b4-spmi-pmic-flat-v1-0-b3488aad9392@oss.qualcomm.com

---
Dmitry Baryshkov (55):
      pinctrl: qcom: spmi-mpp: Use the MPP peripherals for the interrupts
      pinctrl: qcom: spmi-mpp: Use the USID of the PMIC for the interrupts
      gpiolib: Drop gpiochip_populate_parent_fwspec_fourcell()
      pinctrl: qcom: spmi-mpp: Don't report the level of a disabled MPP
      pinctrl: qcom: spmi-mpp: Make direction changes exclusive
      pinctrl: qcom: spmi-mpp: Report the direction of MPPs
      dt-bindings: spmi: Allow several user IDs per device
      dt-bindings: leds: leds-qcom-lpg: Allow using NVMEM cells for SDAM
      dt-bindings: mfd: qcom,spmi-pmic: Describe PMICs as single devices
      driver core: platform: Prefer IRQ resources if the OF node is reused
      driver core: platform: Do not report an OF modalias for configuration nodes
      mfd: core: Allow cells to share the OF node of the parent
      soc: qcom: spmi-pmic: Add a helper to get the base of a function
      nvmem: core: Add a way to get the device and the offset of a cell
      nvmem: qcom-spmi-sdam: Support devices created by the PMIC driver
      nvmem: qcom-spmi-sdam: Add a function to control the PBS trigger
      soc: qcom: pbs: Support devices created by the PMIC driver
      soc: qcom: pbs: Find the PBS of the same PMIC
      thermal: qcom: temp-alarm: Support devices created by the PMIC driver
      iio: inkern: Add a way to get a channel from its specifier
      thermal: qcom: adc-tm5: Support devices created by the PMIC driver
      pinctrl: qcom: spmi-gpio: Support devices created by the PMIC driver
      pinctrl: qcom: spmi: Handle GPIOs and MPPs with one driver
      pinctrl: qcom: spmi: Support devices with both GPIOs and MPPs
      iio: adc: qcom-spmi-adc5: Support devices created by the PMIC driver
      iio: adc: qcom-spmi-vadc: Support devices created by the PMIC driver
      rtc: pm8xxx: Support devices created by the PMIC driver
      power: reset: qcom-pon: Support devices created by the PMIC driver
      Input: pm8941-pwrkey - support devices created by the PMIC driver
      watchdog: pm8916_wdt: Support devices created by the PMIC driver
      leds: rgb: leds-qcom-lpg: Support devices created by the PMIC driver
      leds: rgb: leds-qcom-lpg: Wrap the writes to SDAM
      leds: rgb: leds-qcom-lpg: Support SDAM described by the NVMEM cells
      regulator: qcom_usb_vbus: Support devices created by the PMIC driver
      usb: typec: qcom-pmic-typec: Support devices created by the PMIC driver
      ASoC: codecs: msm8916-wcd-analog: Support devices created by the PMIC driver
      mfd: qcom-pm8008: Fix temperature alarm
      mfd: qcom-spmi-pmic: Support PMICs described by a single device node
      mfd: qcom-spmi-pmic: Describe PM8150B functions
      mfd: qcom-spmi-pmic: Describe PM8150C functions
      mfd: qcom-spmi-pmic: Describe PM8150L functions
      mfd: qcom-spmi-pmic: Describe PM8916 functions
      mfd: qcom-spmi-pmic: Describe PM7250B functions
      mfd: qcom-spmi-pmic: Describe PM7325 functions
      mfd: qcom-spmi-pmic: Describe PM8350C functions
      mfd: qcom-spmi-pmic: Describe PMK8350 functions
      mfd: qcom-spmi-pmic: Describe PM6125 functions
      mfd: qcom-spmi-pmic: Describe PMI632 functions
      arm64: dts: qcom: qrb5165-rb5: Describe PMICs in the board file
      arm64: dts: qcom: sc8180x-primus: Describe PMICs in the board file
      arm64: dts: qcom: qcs6490-rb3gen2: Describe PMICs in the board file
      arm64: dts: qcom: qrb4210-rb2: Describe PMICs in the board file
      arm64: dts: qcom: msm8916: Split msm8916-pm8916.dtsi
      arm64: dts: qcom: msm8916: Describe PM8916 with a single node
      arm64: dts: qcom: apq8016-sbc: Switch to the new PM8916 bindings

 .../devicetree/bindings/leds/leds-qcom-lpg.yaml    |   56 +
 .../devicetree/bindings/mfd/qcom,pm8150.yaml       | 1076 +++++++++++++++++
 .../devicetree/bindings/mfd/qcom,spmi-pmic.yaml    |  211 ++--
 Documentation/devicetree/bindings/spmi/spmi.yaml   |   18 +-
 arch/arm64/boot/dts/qcom/apq8016-sbc.dts           |   47 +-
 .../boot/dts/qcom/apq8016-schneider-hmibsc.dts     |    2 +-
 arch/arm64/boot/dts/qcom/msm8916-acer-a1-724.dts   |    2 +-
 .../boot/dts/qcom/msm8916-alcatel-idol347.dts      |    2 +-
 arch/arm64/boot/dts/qcom/msm8916-asus-z00l.dts     |    2 +-
 arch/arm64/boot/dts/qcom/msm8916-gplus-fl8005a.dts |    2 +-
 arch/arm64/boot/dts/qcom/msm8916-huawei-g7.dts     |    2 +-
 arch/arm64/boot/dts/qcom/msm8916-lg-c50.dts        |    2 +-
 arch/arm64/boot/dts/qcom/msm8916-lg-m216.dts       |    2 +-
 .../boot/dts/qcom/msm8916-longcheer-l8150.dts      |    2 +-
 .../boot/dts/qcom/msm8916-longcheer-l8910.dts      |    2 +-
 .../boot/dts/qcom/msm8916-motorola-common.dtsi     |    2 +-
 arch/arm64/boot/dts/qcom/msm8916-mtp.dts           |    2 +-
 .../arm64/boot/dts/qcom/msm8916-pm8916-legacy.dtsi |   16 +
 ...-pm8916.dtsi => msm8916-pm8916-regulators.dtsi} |   11 +-
 arch/arm64/boot/dts/qcom/msm8916-pm8916.dtsi       |  219 ++--
 .../dts/qcom/msm8916-samsung-a2015-common.dtsi     |    2 +-
 .../dts/qcom/msm8916-samsung-fortuna-common.dtsi   |    2 +-
 .../boot/dts/qcom/msm8916-samsung-gt5-common.dtsi  |    2 +-
 .../boot/dts/qcom/msm8916-samsung-j5-common.dtsi   |    2 +-
 .../boot/dts/qcom/msm8916-samsung-serranove.dts    |    2 +-
 arch/arm64/boot/dts/qcom/msm8916-ufi.dtsi          |    2 +-
 arch/arm64/boot/dts/qcom/msm8916-wiko-chuppito.dts |    2 +-
 .../boot/dts/qcom/msm8916-wingtech-wt865x8.dtsi    |    2 +-
 .../boot/dts/qcom/msm8916-wingtech-wt88047.dts     |    2 +-
 arch/arm64/boot/dts/qcom/qcs6490-rb3gen2.dts       |  649 ++++++----
 arch/arm64/boot/dts/qcom/qrb4210-rb2.dts           |  324 ++++-
 arch/arm64/boot/dts/qcom/qrb5165-rb5.dts           |  668 ++++++-----
 arch/arm64/boot/dts/qcom/sc8180x-primus.dts        |  295 ++++-
 drivers/base/platform.c                            |   34 +-
 drivers/gpio/gpiolib.c                             |   18 -
 drivers/iio/adc/qcom-spmi-adc5.c                   |   21 +-
 drivers/iio/adc/qcom-spmi-vadc.c                   |   12 +-
 drivers/iio/inkern.c                               |   78 +-
 drivers/input/misc/pm8941-pwrkey.c                 |   47 +-
 drivers/leds/rgb/Kconfig                           |    1 +
 drivers/leds/rgb/leds-qcom-lpg.c                   |  159 ++-
 drivers/mfd/Kconfig                                |    1 +
 drivers/mfd/mfd-core.c                             |    6 +
 drivers/mfd/qcom-pm8008.c                          |   11 +-
 drivers/mfd/qcom-spmi-pmic.c                       |  616 +++++++++-
 drivers/nvmem/core.c                               |   31 +
 drivers/nvmem/qcom-spmi-sdam.c                     |  147 ++-
 drivers/pinctrl/qcom/Makefile                      |    1 -
 drivers/pinctrl/qcom/pinctrl-spmi-gpio.c           | 1250 ++++++++++++++++----
 drivers/pinctrl/qcom/pinctrl-spmi-mpp.c            | 1013 ----------------
 drivers/power/reset/qcom-pon.c                     |   16 +-
 drivers/regulator/qcom_usb_vbus-regulator.c        |   13 +-
 drivers/rtc/rtc-pm8xxx.c                           |   16 +-
 drivers/soc/qcom/qcom-pbs.c                        |   48 +-
 drivers/thermal/qcom/Kconfig                       |    4 +-
 drivers/thermal/qcom/qcom-spmi-adc-tm5.c           |  267 ++++-
 drivers/thermal/qcom/qcom-spmi-temp-alarm.c        |   21 +-
 drivers/usb/typec/tcpm/qcom/qcom_pmic_typec.c      |   17 +-
 drivers/watchdog/pm8916_wdt.c                      |   21 +-
 include/dt-bindings/nvmem/qcom,pmic-sdam.h         |   15 +
 include/linux/gpio/driver.h                        |    8 +-
 include/linux/iio/consumer.h                       |   30 +
 include/linux/mfd/core.h                           |   14 +
 include/linux/nvmem-consumer.h                     |    9 +
 include/linux/platform_device.h                    |    3 +
 include/linux/soc/qcom/qcom-spmi-sdam.h            |   23 +
 include/soc/qcom/qcom-spmi-pmic.h                  |   29 +
 sound/soc/codecs/msm8916-wcd-analog.c              |    9 +-
 68 files changed, 5297 insertions(+), 2344 deletions(-)
---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261224-b4-spmi-pmic-flat-4447ec99f34d
prerequisite-change-id: 20261213-qcom-sdam-b5c3387f3473:v1
prerequisite-patch-id: 2ab1b88e5920800429002f7d4d8c2f79c58c5fa0
prerequisite-change-id: 20261008-iio_rescale_platform_ids-0d2a7dac974a:v3
prerequisite-patch-id: 57f82b66b1451d94f98b36df9c45bfb2556b10bc
prerequisite-patch-id: 1ec9fc4e550a114d6ca6665123060497043e32d4

Best regards,
--  
With best wishes
Dmitry

