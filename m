From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Tue, 29 Dec 2026 18:17:05 +0200
Subject: [PATCH RFC v2 09/55] dt-bindings: mfd: qcom,spmi-pmic: Describe
 PMICs as single devices
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-b4-spmi-pmic-flat-v2-9-93df25316059@oss.qualcomm.com>
References: <20261229-b4-spmi-pmic-flat-v2-0-93df25316059@oss.qualcomm.com>
In-Reply-To: <20261229-b4-spmi-pmic-flat-v2-0-93df25316059@oss.qualcomm.com>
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
 linux-sound@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=39107;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=hWT53YEmSW8BlzzQ7LvmRrEvCOKlBQ0ugMGJ0Sf3BYg=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrM90qWOWoebN74caed7H4zkbd8bMU1i6c7hZtj
 QdUW2BqQg6JATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCazPdKgAKCRCLPIo+Aiko
 1XgZCACcyOUVgmqCnAjnjYXylLWBKvzJ6owvog5N8cjLqvW7J5B7xQkO16Ax8pALtu+x6hRB5fA
 5uGj436wK2PymivbyulIzokQGN1PDAtxHY8K5sWqeiyfY5FdVQgXmUxPQS6cytKIdieQAktCPbt
 xk2uHXL+FkwrJM9MXyFC3j93oZtwj9la/c13jPBjfwAaDHu8kbZe1UO+LkxdViEzZylLIzxZSYO
 5aDgpDnaPmvZEowVExdqqXgSywN3vPfE8V1jkAwzEqrPi+fLyXDBiolsl89Nt4qMcXbffx+cwC4
 w2WUrTDAtF9gbIB+1ICZYqthIVlC4Y25OUMWju1AiZh9Hh+/
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Qualcomm SPMI PMICs are described as a set of nodes, one for each SPMI
user ID, with a subnode for each function of the PMIC. The subnodes
carry register offsets and interrupts, the latter also repeating the
user ID. All of that is fixed by the PMIC type, yet it has to be
duplicated for each instance of the PMIC, leading to one DTSI file per
PMIC (and per user ID, if a platform has several of them).

Follow the example of PM8008 and describe the whole PMIC with a single
node, which lists all user IDs in the reg property. GPIO controller,
interrupt controller and temperature alarm are described by the PMIC
node, subnodes are only used by the functions which need board-specific
configuration.

The thermal monitoring function (ADC_TM) is described by the ADC node,
like on ADC5 Gen3: the monitored channels are marked with qcom,adc-tm and
the thermal sensor ID is the ADC channel number. The existing bindings
describe each monitored channel again in a subnode of the adc-tm node,
repeating its settings, and use the index of the monitoring slot as the
sensor ID, although the slots can be assigned by the driver.

The PMIC node is also the pin controller for all GPIOs and MPPs. Two pin
controllers can not share a node, as the pinctrl core resolves a pin
state to the controller of the node it is found under. So the GPIOs and
the MPPs are lines of one GPIO and interrupt controller, the GPIOs
followed by the MPPs, and gpio-ranges and gpio-line-names count both.
The pin states, also those of the MPPs, are grouped in the pinctrl
subnode. There is no separate MPP subnode. The PMIC node may have a
default pin state, which its pin controller applies to itself, for the
pins set up by the board but not used by any device.

Start with PM6125, PM7250B, PM7325, PM8150, PM8150B, PM8150C, PM8150L,
PM8350C, PM8916, PMI632 and PMK8350. Use one schema for all of them, as
they differ only in the number of GPIOs and in the set of functions. The
nodes still have the qcom,spmi-pmic fallback, so qcom,spmi-pmic.yaml
applies to them too. Keep it describing the existing format and make it
reference the new schema if the node lists several user IDs or, for the
PMICs having just one, if it has no #address-cells. Existing descriptions
stay valid, mixing the two is not allowed.

The memory of all SDAM modules is described as a contiguous space, making
it hard to see which module is being used. Add a macro to get the offset
from the number of the module.

PMC8180 and PMC8180C, used on SC8180X, identify themselves as PM8150 and
PM8150C. Use those as fallbacks. Other compatible strings do not change.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 .../devicetree/bindings/mfd/qcom,pm8150.yaml       | 1076 ++++++++++++++++++++
 .../devicetree/bindings/mfd/qcom,spmi-pmic.yaml    |  211 ++--
 include/dt-bindings/nvmem/qcom,pmic-sdam.h         |   15 +
 3 files changed, 1218 insertions(+), 84 deletions(-)

diff --git a/Documentation/devicetree/bindings/mfd/qcom,pm8150.yaml b/Documentation/devicetree/bindings/mfd/qcom,pm8150.yaml
new file mode 100644
index 000000000000..b11d04377f45
--- /dev/null
+++ b/Documentation/devicetree/bindings/mfd/qcom,pm8150.yaml
@@ -0,0 +1,1076 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/mfd/qcom,pm8150.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Qualcomm PM8150, PM8916 and similar SPMI PMICs
+
+maintainers:
+  - Dmitry Baryshkov <lumag@kernel.org>
+
+description:
+  Qualcomm SPMI PMICs described by a single device node, which lists all SPMI
+  user IDs used by the PMIC. Register offsets and interrupts of the PMIC
+  functions are implied by the PMIC compatible. Subnodes are only used by the
+  functions which need board-specific configuration. Functions which don't need
+  any (RTC, watchdog) are present unless their subnode is disabled.
+
+  The PMIC node is the pin, GPIO and interrupt controller for all GPIOs and
+  MPPs (Multi-Purpose Pins) of the PMIC. Its lines are the GPIOs, followed by
+  the MPPs if the PMIC has any, so the number of lines is the number of GPIOs
+  plus the number of MPPs. For example, on PM8916 the lines 1-4 are GPIO1-GPIO4
+  and the lines 5-8 are MPP1-MPP4.
+
+properties:
+  reg:
+    minItems: 1
+    maxItems: 2
+    description: one entry per SPMI user ID used by the PMIC
+
+  '#address-cells': false
+
+  '#size-cells': false
+
+  labibb: false
+
+  regulators: false
+
+  gpio-controller: true
+
+  '#gpio-cells':
+    const: 2
+    description:
+      The first cell is the one-based line number, counting the GPIOs and then
+      the MPPs, the second cell is the GPIO flags.
+
+  gpio-ranges:
+    maxItems: 1
+    description:
+      Maps all lines, the GPIOs followed by the MPPs, to the pins of the PMIC.
+
+  gpio-line-names:
+    description: Names of all lines, the GPIOs followed by the MPPs.
+
+  gpio-reserved-ranges: true
+
+  interrupt-controller: true
+
+  '#interrupt-cells':
+    const: 2
+    description:
+      The first cell is the one-based line number, counting the GPIOs and then
+      the MPPs, the second cell is the interrupt type.
+
+  '#thermal-sensor-cells':
+    const: 0
+
+  pinctrl-0:
+    description:
+      Pin state applied by the PMIC to its own pins when its pin controller is
+      registered, for the pins set up by the board but not used by any device.
+    maxItems: 1
+
+  pinctrl-names:
+    items:
+      - const: default
+
+  io-channels:
+    items:
+      - description: ADC channel for the die temperature
+
+  io-channel-names:
+    items:
+      - const: thermal
+
+  adc:
+    type: object
+    additionalProperties: false
+    description: ADC channels used by the board
+
+    properties:
+      '#address-cells':
+        const: 1
+
+      '#size-cells':
+        const: 0
+
+      '#io-channel-cells':
+        const: 1
+
+      '#thermal-sensor-cells':
+        const: 1
+        description:
+          The cell is the number of an ADC channel marked with qcom,adc-tm.
+
+    patternProperties:
+      '^channel@[0-9a-f]+$':
+        type: object
+        unevaluatedProperties: false
+        $ref: /schemas/iio/adc/qcom,spmi-vadc-common.yaml
+
+        properties:
+          qcom,adc-tm:
+            description:
+              ADC_TM is a threshold monitoring function of the PMIC, which
+              measures the channel periodically and triggers an interrupt
+              when a threshold is crossed. It can monitor up to 8 channels.
+              This property indicates ADC_TM monitoring is done on this
+              channel. Except on PMK8350, ADC_TM uses one decimation and
+              number of samples for all channels, so all monitored channels
+              must use the same qcom,decimation and qcom,avg-samples.
+            type: boolean
+
+    required:
+      - '#address-cells'
+      - '#size-cells'
+      - '#io-channel-cells'
+
+    if:
+      not:
+        patternProperties:
+          '^channel@[0-9a-f]+$':
+            not:
+              required:
+                - qcom,adc-tm
+    then:
+      required:
+        - '#thermal-sensor-cells'
+
+  audio-codec:
+    type: object
+    additionalProperties: false
+
+    properties:
+      '#sound-dai-cells':
+        const: 1
+
+      vdd-cdc-io-supply:
+        description: 1.8V buck supply
+
+      vdd-cdc-tx-rx-cx-supply:
+        description: 1.8V SIDO buck supply
+
+      vdd-micbias-supply:
+        description: micbias supply
+
+      qcom,mbhc-vthreshold-low:
+        $ref: /schemas/types.yaml#/definitions/uint32-array
+        description:
+          Threshold voltages in mV for 5-button detection on headset when MBHC
+          is powered by an internal current source.
+        minItems: 5
+        maxItems: 5
+
+      qcom,mbhc-vthreshold-high:
+        $ref: /schemas/types.yaml#/definitions/uint32-array
+        description:
+          Threshold voltages in mV for 5-button detection on headset when MBHC
+          is powered from micbias.
+        minItems: 5
+        maxItems: 5
+
+      qcom,micbias-lvl:
+        $ref: /schemas/types.yaml#/definitions/uint32
+        description: Voltage (mV) for Mic Bias
+
+      qcom,hphl-jack-type-normally-open:
+        type: boolean
+        description: The HPHL pin on the jack is Normally Open
+
+      qcom,gnd-jack-type-normally-open:
+        type: boolean
+        description: The GND pin on the jack is Normally Open
+
+      qcom,micbias1-ext-cap:
+        type: boolean
+        description: micbias1 has an external capacitor
+
+      qcom,micbias2-ext-cap:
+        type: boolean
+        description: micbias2 has an external capacitor
+
+    required:
+      - '#sound-dai-cells'
+      - vdd-cdc-io-supply
+      - vdd-cdc-tx-rx-cx-supply
+      - vdd-micbias-supply
+
+  nvram:
+    type: object
+    $ref: /schemas/nvmem/nvmem.yaml#
+    unevaluatedProperties: false
+    description:
+      Memory of all SDAM modules of the PMIC as a contiguous space. Each module
+      is a page of 128 bytes, the first one starts at offset 0. The registers of
+      the module which are not a part of the memory are not included. Offsets in
+      the module are counted from the start of its memory, which is register
+      0x40. Use PMIC_SDAM() from dt-bindings/nvmem/qcom,pmic-sdam.h to get the
+      offset from the number of the module.
+
+    required:
+      - nvmem-layout
+
+  pinctrl:
+    type: object
+    additionalProperties: false
+    description: Pin states of the GPIOs and the MPPs
+
+    patternProperties:
+      '-state$':
+        oneOf:
+          - $ref: /schemas/pinctrl/qcom,pmic-gpio.yaml#/$defs/qcom-pmic-gpio-state
+          - $ref: /schemas/pinctrl/qcom,pmic-mpp.yaml#/$defs/qcom-pmic-mpp-state
+          - type: object
+            patternProperties:
+              '(pinconf|-pins)$':
+                oneOf:
+                  - $ref: /schemas/pinctrl/qcom,pmic-gpio.yaml#/$defs/qcom-pmic-gpio-state
+                  - $ref: /schemas/pinctrl/qcom,pmic-mpp.yaml#/$defs/qcom-pmic-mpp-state
+            additionalProperties: false
+
+  pwm:
+    type: object
+    additionalProperties: false
+
+    properties:
+      '#address-cells':
+        const: 1
+
+      '#size-cells':
+        const: 0
+
+      '#pwm-cells':
+        const: 2
+
+      qcom,power-source:
+        $ref: /schemas/types.yaml#/definitions/uint32
+        description: power source used to drive the outputs
+        enum: [ 0, 1, 3 ]
+
+      nvmem-cells:
+        minItems: 1
+        items:
+          - description: SDAM module with the channel data
+          - description: SDAM module with the LUT
+
+      nvmem-cell-names:
+        minItems: 1
+        items:
+          - const: lpg_chan_sdam
+          - const: lut_sdam
+
+      qcom,dtest:
+        $ref: /schemas/types.yaml#/definitions/uint32-matrix
+        description: DTEST line configuration for each of the channels
+        items:
+          items:
+            - description: dtest line to attach
+            - description: flags for the attachment
+
+      multi-led:
+        type: object
+        $ref: /schemas/leds/leds-class-multicolor.yaml#
+        unevaluatedProperties: false
+
+        properties:
+          '#address-cells':
+            const: 1
+
+          '#size-cells':
+            const: 0
+
+        patternProperties:
+          '^led@[0-9a-f]$':
+            type: object
+            $ref: /schemas/leds/common.yaml#
+            unevaluatedProperties: false
+
+            properties:
+              reg:
+                maxItems: 1
+
+            required:
+              - reg
+
+    patternProperties:
+      '^led@[0-9a-f]$':
+        type: object
+        $ref: /schemas/leds/common.yaml#
+        unevaluatedProperties: false
+
+        properties:
+          reg:
+            maxItems: 1
+
+        required:
+          - reg
+
+    required:
+      - '#pwm-cells'
+
+    dependentRequired:
+      nvmem-cells: [ nvmem-cell-names ]
+
+  pwrkey:
+    type: object
+    $ref: '#/$defs/key'
+    unevaluatedProperties: false
+
+  resin:
+    type: object
+    $ref: '#/$defs/key'
+    unevaluatedProperties: false
+
+    properties:
+      wakeup-source: true
+
+  rtc:
+    type: object
+    additionalProperties: false
+
+    properties:
+      allow-set-time:
+        $ref: /schemas/types.yaml#/definitions/flag
+        description:
+          Indicates that the setting of RTC time is allowed by the host CPU.
+
+      nvmem-cells:
+        items:
+          - description:
+              four-byte nvmem cell holding a little-endian offset from the
+              Unix epoch representing the time when the RTC timer was last
+              reset
+
+      nvmem-cell-names:
+        items:
+          - const: offset
+
+      qcom,no-alarm:
+        type: boolean
+        description: RTC alarm is not owned by the OS
+
+      qcom,uefi-rtc-info:
+        type: boolean
+        description:
+          RTC offset is stored as a four-byte GPS time offset in a 12-byte UEFI
+          variable 882f8c2b-9646-435f-8de5-f208ff80c1bd-RTCInfo
+
+      wakeup-source: true
+
+  watchdog:
+    type: object
+    $ref: /schemas/watchdog/watchdog.yaml#
+    unevaluatedProperties: false
+
+  typec:
+    type: object
+    additionalProperties: false
+
+    properties:
+      connector:
+        type: object
+        $ref: /schemas/connector/usb-connector.yaml#
+        unevaluatedProperties: false
+
+      vdd-pdphy-supply:
+        description: VDD regulator supply to the PDPHY.
+
+    required:
+      - connector
+
+  regulator-usb-vbus:
+    type: object
+    $ref: /schemas/regulator/regulator.yaml#
+    unevaluatedProperties: false
+    description: VBUS output
+
+    properties:
+      regulator-min-microamp:
+        multipleOf: 500000
+        minimum: 500000
+        maximum: 3000000
+
+      regulator-max-microamp:
+        multipleOf: 500000
+        minimum: 500000
+        maximum: 3000000
+
+    required:
+      - regulator-min-microamp
+      - regulator-max-microamp
+
+patternProperties:
+  '@': false
+
+  '-hog(-[0-9]+)?$':
+    type: object
+    required:
+      - gpio-hog
+
+  '^mode-.*$':
+    $ref: /schemas/types.yaml#/definitions/uint32-array
+    description: Reboot mode values, see power/reset/reboot-mode.yaml
+    maxItems: 1
+
+required:
+  - gpio-controller
+  - '#gpio-cells'
+  - gpio-ranges
+  - interrupt-controller
+  - '#interrupt-cells'
+
+allOf:
+  - if:
+      properties:
+        compatible:
+          contains:
+            const: qcom,pm8916
+    then:
+      properties:
+        gpio-line-names:
+          minItems: 8
+          maxItems: 8
+
+        gpio-reserved-ranges:
+          minItems: 1
+          maxItems: 2
+
+        adc:
+          description:
+            The 625 mV and 1.25 V references, GND and VDD channels are used for
+            calibration.
+
+          properties:
+            '#thermal-sensor-cells': false
+
+          required:
+            - channel@9
+            - channel@a
+            - channel@e
+            - channel@f
+
+          patternProperties:
+            '^channel@[0-9a-f]+$':
+              properties:
+                qcom,decimation:
+                  enum: [ 512, 1024, 2048, 4096 ]
+                  default: 512
+
+                qcom,hw-settle-time:
+                  enum: [ 0, 100, 200, 300, 400, 500, 600, 700, 800, 900,
+                          1, 2, 4, 6, 8, 10 ]
+                  default: 0
+
+                qcom,avg-samples:
+                  enum: [ 1, 2, 4, 8, 16, 32, 64, 128, 256, 512 ]
+                  default: 1
+
+                qcom,adc-tm: false
+    else:
+      properties:
+        audio-codec: false
+        watchdog: false
+
+        pinctrl:
+          patternProperties:
+            '-state$':
+              oneOf:
+                - $ref: /schemas/pinctrl/qcom,pmic-gpio.yaml#/$defs/qcom-pmic-gpio-state
+                - type: object
+                  patternProperties:
+                    '(pinconf|-pins)$':
+                      $ref: /schemas/pinctrl/qcom,pmic-gpio.yaml#/$defs/qcom-pmic-gpio-state
+                  additionalProperties: false
+
+  - if:
+      properties:
+        compatible:
+          contains:
+            const: qcom,pmk8350
+    then:
+      properties:
+        adc:
+          patternProperties:
+            '^channel@[0-9a-f]+$':
+              properties:
+                qcom,decimation:
+                  enum: [ 85, 340, 1360 ]
+                  default: 1360
+
+                qcom,hw-settle-time:
+                  enum: [ 15, 100, 200, 300, 400, 500, 600, 700, 1000, 2000,
+                          4000, 8000, 16000, 32000, 64000, 128000 ]
+                  default: 15
+
+                qcom,avg-samples:
+                  enum: [ 1, 2, 4, 8, 16 ]
+                  default: 1
+
+        gpio-line-names:
+          minItems: 4
+          maxItems: 4
+
+        gpio-reserved-ranges:
+          minItems: 1
+          maxItems: 2
+
+        '#thermal-sensor-cells': false
+        io-channels: false
+        io-channel-names: false
+        pwm: false
+
+      patternProperties:
+        '^mode-.*$': false
+
+  - if:
+      properties:
+        compatible:
+          contains:
+            enum:
+              - qcom,pm6125
+              - qcom,pm7250b
+              - qcom,pm8150
+              - qcom,pm8150b
+              - qcom,pm8150c
+              - qcom,pm8150l
+              - qcom,pmi632
+    then:
+      properties:
+        adc:
+          patternProperties:
+            '^channel@[0-9a-f]+$':
+              properties:
+                qcom,decimation:
+                  enum: [ 250, 420, 840 ]
+                  default: 840
+
+                qcom,hw-settle-time:
+                  enum: [ 15, 100, 200, 300, 400, 500, 600, 700, 800, 900,
+                          1, 2, 4, 6, 8, 10, 16, 32, 64, 128 ]
+                  default: 15
+
+                qcom,avg-samples:
+                  enum: [ 1, 2, 4, 8, 16 ]
+                  default: 1
+
+  - if:
+      properties:
+        compatible:
+          contains:
+            enum:
+              - qcom,pm7325
+              - qcom,pm8350c
+              - qcom,pmk8350
+    then:
+      properties:
+        reg:
+          maxItems: 1
+    else:
+      properties:
+        reg:
+          minItems: 2
+
+  - if:
+      properties:
+        compatible:
+          contains:
+            enum:
+              - qcom,pm7325
+              - qcom,pm8350c
+    then:
+      properties:
+        adc: false
+        pwrkey: false
+        resin: false
+        rtc: false
+
+      patternProperties:
+        '^mode-.*$': false
+
+  - if:
+      properties:
+        compatible:
+          contains:
+            const: qcom,pm6125
+    then:
+      properties:
+        gpio-line-names:
+          minItems: 9
+          maxItems: 9
+
+        gpio-reserved-ranges:
+          minItems: 1
+          maxItems: 5
+
+        pwm: false
+
+  - if:
+      properties:
+        compatible:
+          contains:
+            const: qcom,pm7325
+    then:
+      properties:
+        gpio-line-names:
+          minItems: 10
+          maxItems: 10
+
+        gpio-reserved-ranges:
+          minItems: 1
+          maxItems: 5
+
+        pwm: false
+
+  - if:
+      properties:
+        compatible:
+          contains:
+            const: qcom,pm8350c
+    then:
+      properties:
+        gpio-line-names:
+          minItems: 9
+          maxItems: 9
+
+        gpio-reserved-ranges:
+          minItems: 1
+          maxItems: 5
+
+        pwm:
+          properties:
+            nvmem-cells:
+              minItems: 2
+
+            nvmem-cell-names:
+              minItems: 2
+
+  - if:
+      properties:
+        compatible:
+          contains:
+            const: qcom,pmi632
+    then:
+      properties:
+        gpio-line-names:
+          minItems: 8
+          maxItems: 8
+
+        gpio-reserved-ranges:
+          minItems: 1
+          maxItems: 4
+
+        pwrkey: false
+        resin: false
+        rtc: false
+
+        pwm:
+          properties:
+            nvmem-cells:
+              maxItems: 1
+
+            nvmem-cell-names:
+              maxItems: 1
+
+        typec:
+          properties:
+            vdd-pdphy-supply: false
+
+      patternProperties:
+        '^mode-.*$': false
+    else:
+      properties:
+        typec:
+          required:
+            - vdd-pdphy-supply
+
+  - if:
+      not:
+        properties:
+          compatible:
+            contains:
+              enum:
+                - qcom,pm8350c
+                - qcom,pmi632
+    then:
+      properties:
+        pwm:
+          properties:
+            nvmem-cells: false
+            nvmem-cell-names: false
+
+  - if:
+      properties:
+        compatible:
+          contains:
+            const: qcom,pm8150
+    then:
+      properties:
+        gpio-line-names:
+          minItems: 10
+          maxItems: 10
+
+        gpio-reserved-ranges:
+          minItems: 1
+          maxItems: 5
+
+        pwm: false
+
+  - if:
+      properties:
+        compatible:
+          contains:
+            enum:
+              - qcom,pm7250b
+              - qcom,pm8150b
+              - qcom,pm8150c
+              - qcom,pm8150l
+    then:
+      properties:
+        gpio-line-names:
+          minItems: 12
+          maxItems: 12
+
+        gpio-reserved-ranges:
+          minItems: 1
+          maxItems: 6
+
+        pwrkey: false
+        resin: false
+        rtc: false
+
+      patternProperties:
+        '^mode-.*$': false
+
+  - if:
+      not:
+        properties:
+          compatible:
+            contains:
+              enum:
+                - qcom,pm6125
+                - qcom,pm8150
+                - qcom,pm8150b
+                - qcom,pmi632
+                - qcom,pmk8350
+    then:
+      properties:
+        nvram: false
+
+  - if:
+      properties:
+        compatible:
+          contains:
+            const: qcom,pm7250b
+    then:
+      properties:
+        pwm: false
+
+  - if:
+      not:
+        properties:
+          compatible:
+            contains:
+              enum:
+                - qcom,pm7250b
+                - qcom,pm8150b
+                - qcom,pmi632
+    then:
+      properties:
+        typec: false
+        regulator-usb-vbus: false
+
+additionalProperties: true
+
+$defs:
+  key:
+    $ref: /schemas/input/input.yaml#
+
+    properties:
+      debounce:
+        $ref: /schemas/types.yaml#/definitions/uint32
+        description:
+          Time in microseconds that key must be pressed or released for state
+          change interrupt to trigger.
+
+      bias-pull-up:
+        $ref: /schemas/types.yaml#/definitions/flag
+        description: Enable pull up of the input pin.
+
+examples:
+  - |
+    #include <dt-bindings/iio/qcom,spmi-vadc.h>
+    #include <dt-bindings/input/input.h>
+    #include <dt-bindings/nvmem/qcom,pmic-sdam.h>
+    #include <dt-bindings/spmi/spmi.h>
+
+    spmi {
+        #address-cells = <2>;
+        #size-cells = <0>;
+
+        pm8150: pmic@0 {
+            compatible = "qcom,pm8150", "qcom,spmi-pmic";
+            reg = <0x0 SPMI_USID>, <0x1 SPMI_USID>;
+
+            gpio-controller;
+            #gpio-cells = <2>;
+            gpio-ranges = <&pm8150 0 0 10>;
+
+            interrupt-controller;
+            #interrupt-cells = <2>;
+
+            #thermal-sensor-cells = <0>;
+            io-channels = <&pm8150_adc ADC5_DIE_TEMP>;
+            io-channel-names = "thermal";
+
+            pm8150_adc: adc {
+                #address-cells = <1>;
+                #size-cells = <0>;
+                #io-channel-cells = <1>;
+                #thermal-sensor-cells = <1>;
+
+                channel@6 {
+                    reg = <ADC5_DIE_TEMP>;
+                    label = "die_temp";
+                };
+
+                channel@4f {
+                    reg = <ADC5_AMUX_THM3_100K_PU>;
+                    qcom,ratiometric;
+                    qcom,hw-settle-time = <200>;
+                    qcom,adc-tm;
+                    label = "board_therm";
+                };
+            };
+
+            nvram {
+                nvmem-layout {
+                    compatible = "fixed-layout";
+                    #address-cells = <1>;
+                    #size-cells = <1>;
+
+                    reboot-reason@88 {
+                        reg = <PMIC_SDAM(2, 0x08) 0x1>;
+                        bits = <1 7>;
+                    };
+                };
+            };
+
+            pwrkey {
+                debounce = <15625>;
+                bias-pull-up;
+                linux,code = <KEY_POWER>;
+            };
+        };
+    };
+
+  - |
+    #include <dt-bindings/iio/qcom,spmi-vadc.h>
+    #include <dt-bindings/input/input.h>
+    #include <dt-bindings/pinctrl/qcom,pmic-mpp.h>
+    #include <dt-bindings/spmi/spmi.h>
+
+    spmi {
+        #address-cells = <2>;
+        #size-cells = <0>;
+
+        pm8916: pmic@0 {
+            compatible = "qcom,pm8916", "qcom,spmi-pmic";
+            reg = <0x0 SPMI_USID>, <0x1 SPMI_USID>;
+
+            gpio-controller;
+            #gpio-cells = <2>;
+            gpio-ranges = <&pm8916 0 0 8>;
+
+            interrupt-controller;
+            #interrupt-cells = <2>;
+
+            #thermal-sensor-cells = <0>;
+            io-channels = <&pm8916_vadc VADC_DIE_TEMP>;
+            io-channel-names = "thermal";
+
+            pm8916_vadc: adc {
+                #address-cells = <1>;
+                #size-cells = <0>;
+                #io-channel-cells = <1>;
+
+                channel@8 {
+                    reg = <VADC_DIE_TEMP>;
+                };
+
+                channel@9 {
+                    reg = <VADC_REF_625MV>;
+                };
+
+                channel@a {
+                    reg = <VADC_REF_1250MV>;
+                };
+
+                channel@e {
+                    reg = <VADC_GND_REF>;
+                };
+
+                channel@f {
+                    reg = <VADC_VDD_VADC>;
+                };
+            };
+
+            audio-codec {
+                vdd-cdc-io-supply = <&pm8916_l5>;
+                vdd-cdc-tx-rx-cx-supply = <&pm8916_l5>;
+                vdd-micbias-supply = <&pm8916_l13>;
+                #sound-dai-cells = <1>;
+            };
+
+            pinctrl {
+                led-state {
+                    pins = "mpp2", "mpp3";
+                    function = "digital";
+                    output-low;
+                };
+            };
+
+            pwrkey {
+                debounce = <15625>;
+                bias-pull-up;
+                linux,code = <KEY_POWER>;
+            };
+
+            watchdog {
+                timeout-sec = <60>;
+            };
+        };
+    };
+
+  - |
+    #include <dt-bindings/iio/qcom,spmi-adc7-pmk8350.h>
+    #include <dt-bindings/leds/common.h>
+    #include <dt-bindings/nvmem/qcom,pmic-sdam.h>
+    #include <dt-bindings/spmi/spmi.h>
+
+    spmi {
+        #address-cells = <2>;
+        #size-cells = <0>;
+
+        pmk8350: pmic@0 {
+            compatible = "qcom,pmk8350", "qcom,spmi-pmic";
+            reg = <0x0 SPMI_USID>;
+
+            gpio-controller;
+            #gpio-cells = <2>;
+            gpio-ranges = <&pmk8350 0 0 4>;
+
+            interrupt-controller;
+            #interrupt-cells = <2>;
+
+            adc {
+                #address-cells = <1>;
+                #size-cells = <0>;
+                #io-channel-cells = <1>;
+                #thermal-sensor-cells = <1>;
+
+                channel@44 {
+                    reg = <PMK8350_ADC7_AMUX_THM1_100K_PU>;
+                    qcom,ratiometric;
+                    qcom,hw-settle-time = <200>;
+                    qcom,adc-tm;
+                    label = "xo_therm";
+                };
+            };
+
+            nvram {
+                nvmem-layout {
+                    compatible = "fixed-layout";
+                    #address-cells = <1>;
+                    #size-cells = <1>;
+
+                    pmk8350_sdam_21: sdam@a00 {
+                        reg = <PMIC_SDAM(21, 0x0) 0x80>;
+                    };
+
+                    pmk8350_sdam_22: sdam@a80 {
+                        reg = <PMIC_SDAM(22, 0x0) 0x80>;
+                    };
+                };
+            };
+        };
+
+        pm8350c: pmic@2 {
+            compatible = "qcom,pm8350c", "qcom,spmi-pmic";
+            reg = <0x2 SPMI_USID>;
+
+            gpio-controller;
+            #gpio-cells = <2>;
+            gpio-ranges = <&pm8350c 0 0 9>;
+
+            interrupt-controller;
+            #interrupt-cells = <2>;
+
+            #thermal-sensor-cells = <0>;
+
+            pwm {
+                #address-cells = <1>;
+                #size-cells = <0>;
+                #pwm-cells = <2>;
+
+                nvmem-cells = <&pmk8350_sdam_21>, <&pmk8350_sdam_22>;
+                nvmem-cell-names = "lpg_chan_sdam", "lut_sdam";
+
+                led@1 {
+                    reg = <1>;
+                    color = <LED_COLOR_ID_GREEN>;
+                    function = LED_FUNCTION_INDICATOR;
+                };
+            };
+        };
+    };
+  - |
+    #include <dt-bindings/leds/common.h>
+    #include <dt-bindings/nvmem/qcom,pmic-sdam.h>
+    #include <dt-bindings/spmi/spmi.h>
+
+    spmi {
+        #address-cells = <2>;
+        #size-cells = <0>;
+
+        pmi632: pmic@2 {
+            compatible = "qcom,pmi632", "qcom,spmi-pmic";
+            reg = <0x2 SPMI_USID>, <0x3 SPMI_USID>;
+
+            gpio-controller;
+            #gpio-cells = <2>;
+            gpio-ranges = <&pmi632 0 0 8>;
+
+            interrupt-controller;
+            #interrupt-cells = <2>;
+
+            #thermal-sensor-cells = <0>;
+
+            nvram {
+                nvmem-layout {
+                    compatible = "fixed-layout";
+                    #address-cells = <1>;
+                    #size-cells = <1>;
+
+                    pmi632_sdam_7: sdam@300 {
+                        reg = <PMIC_SDAM(7, 0x0) 0x80>;
+                    };
+                };
+            };
+
+            pwm {
+                #address-cells = <1>;
+                #size-cells = <0>;
+                #pwm-cells = <2>;
+
+                nvmem-cells = <&pmi632_sdam_7>;
+                nvmem-cell-names = "lpg_chan_sdam";
+
+                led@1 {
+                    reg = <1>;
+                    color = <LED_COLOR_ID_RED>;
+                    function = LED_FUNCTION_INDICATOR;
+                };
+            };
+        };
+    };
diff --git a/Documentation/devicetree/bindings/mfd/qcom,spmi-pmic.yaml b/Documentation/devicetree/bindings/mfd/qcom,spmi-pmic.yaml
index 7a889d888383..9f3fef16be96 100644
--- a/Documentation/devicetree/bindings/mfd/qcom,spmi-pmic.yaml
+++ b/Documentation/devicetree/bindings/mfd/qcom,spmi-pmic.yaml
@@ -31,85 +31,94 @@ properties:
         deprecated: true
 
   compatible:
-    items:
-      - enum:
-          - qcom,pm2250
-          - qcom,pm6125
-          - qcom,pm6150
-          - qcom,pm6150l
-          - qcom,pm6350
-          - qcom,pm660
-          - qcom,pm660l
-          - qcom,pm7250b
-          - qcom,pm7550ba
-          - qcom,pm7325
-          - qcom,pm7550
-          - qcom,pm8004
-          - qcom,pm8005
-          - qcom,pm8009
-          - qcom,pm8010
-          - qcom,pm8019
-          - qcom,pm8028
-          - qcom,pm8110
-          - qcom,pm8150
-          - qcom,pm8150b
-          - qcom,pm8150c
-          - qcom,pm8150l
-          - qcom,pm8226
-          - qcom,pm8350
-          - qcom,pm8350b
-          - qcom,pm8350c
-          - qcom,pm8450
-          - qcom,pm8550
-          - qcom,pm8550b
-          - qcom,pm8550ve
-          - qcom,pm8550vs
-          - qcom,pm8841
-          - qcom,pm8909
-          - qcom,pm8916
-          - qcom,pm8937
-          - qcom,pm8941
-          - qcom,pm8950
-          - qcom,pm8953
-          - qcom,pm8994
-          - qcom,pm8998
-          - qcom,pma8084
-          - qcom,pmau0102
-          - qcom,pmc8180
-          - qcom,pmc8180c
-          - qcom,pmc8380
-          - qcom,pmcx0102
-          - qcom,pmd8028
-          - qcom,pmd9635
-          - qcom,pmg1110
-          - qcom,pmh0101
-          - qcom,pmh0104
-          - qcom,pmh0110
-          - qcom,pmi632
-          - qcom,pmi8950
-          - qcom,pmi8962
-          - qcom,pmi8994
-          - qcom,pmi8998
-          - qcom,pmih0108
-          - qcom,pmiv0104
-          - qcom,pmk8002
-          - qcom,pmk8350
-          - qcom,pmk8550
-          - qcom,pmk8850
-          - qcom,pmm8155au
-          - qcom,pmm8654au
-          - qcom,pmp8074
-          - qcom,pmr735a
-          - qcom,pmr735b
-          - qcom,pmr735d
-          - qcom,pms405
-          - qcom,pmx55
-          - qcom,pmx65
-          - qcom,pmx75
-          - qcom,smb2351
-          - qcom,smb2360
-          - qcom,smb2370
-      - const: qcom,spmi-pmic
+    oneOf:
+      - items:
+          - enum:
+              - qcom,pm2250
+              - qcom,pm6125
+              - qcom,pm6150
+              - qcom,pm6150l
+              - qcom,pm6350
+              - qcom,pm660
+              - qcom,pm660l
+              - qcom,pm7250b
+              - qcom,pm7550ba
+              - qcom,pm7325
+              - qcom,pm7550
+              - qcom,pm8004
+              - qcom,pm8005
+              - qcom,pm8009
+              - qcom,pm8010
+              - qcom,pm8019
+              - qcom,pm8028
+              - qcom,pm8110
+              - qcom,pm8150
+              - qcom,pm8150b
+              - qcom,pm8150c
+              - qcom,pm8150l
+              - qcom,pm8226
+              - qcom,pm8350
+              - qcom,pm8350b
+              - qcom,pm8350c
+              - qcom,pm8450
+              - qcom,pm8550
+              - qcom,pm8550b
+              - qcom,pm8550ve
+              - qcom,pm8550vs
+              - qcom,pm8841
+              - qcom,pm8909
+              - qcom,pm8916
+              - qcom,pm8937
+              - qcom,pm8941
+              - qcom,pm8950
+              - qcom,pm8953
+              - qcom,pm8994
+              - qcom,pm8998
+              - qcom,pma8084
+              - qcom,pmau0102
+              - qcom,pmc8180
+              - qcom,pmc8180c
+              - qcom,pmc8380
+              - qcom,pmcx0102
+              - qcom,pmd8028
+              - qcom,pmd9635
+              - qcom,pmg1110
+              - qcom,pmh0101
+              - qcom,pmh0104
+              - qcom,pmh0110
+              - qcom,pmi632
+              - qcom,pmi8950
+              - qcom,pmi8962
+              - qcom,pmi8994
+              - qcom,pmi8998
+              - qcom,pmih0108
+              - qcom,pmiv0104
+              - qcom,pmk8002
+              - qcom,pmk8350
+              - qcom,pmk8550
+              - qcom,pmk8850
+              - qcom,pmm8155au
+              - qcom,pmm8654au
+              - qcom,pmp8074
+              - qcom,pmr735a
+              - qcom,pmr735b
+              - qcom,pmr735d
+              - qcom,pms405
+              - qcom,pmx55
+              - qcom,pmx65
+              - qcom,pmx75
+              - qcom,smb2351
+              - qcom,smb2360
+              - qcom,smb2370
+          - const: qcom,spmi-pmic
+      - items:
+          - const: qcom,pmc8180
+          - const: qcom,pm8150
+          - const: qcom,spmi-pmic
+      - items:
+          - const: qcom,pmc8180c
+          - const: qcom,pm8150c
+          - const: qcom,spmi-pmic
 
   reg:
     minItems: 1
@@ -129,10 +138,6 @@ properties:
     type: object
     $ref: /schemas/regulator/qcom,spmi-regulator.yaml#
 
-  pwm:
-    type: object
-    $ref: /schemas/leds/leds-qcom-lpg.yaml#
-
 patternProperties:
   "^adc@[0-9a-f]+$":
     type: object
@@ -250,7 +255,45 @@ allOf:
         "^adc-tm@[0-9a-f]+$":
           $ref: /schemas/thermal/qcom-spmi-adc-tm5.yaml#
 
-additionalProperties: false
+  # All user IDs in one node, PMIC functions have no device nodes
+  - if:
+      anyOf:
+        - properties:
+            reg:
+              minItems: 2
+        - properties:
+            compatible:
+              contains:
+                enum:
+                  - qcom,pm7325
+                  - qcom,pm8350c
+                  - qcom,pmk8350
+            '#address-cells': false
+    then:
+      $ref: /schemas/mfd/qcom,pm8150.yaml#
+
+      properties:
+        compatible:
+          contains:
+            enum:
+              - qcom,pm6125
+              - qcom,pm7250b
+              - qcom,pm7325
+              - qcom,pm8150
+              - qcom,pm8150b
+              - qcom,pm8150c
+              - qcom,pm8150l
+              - qcom,pm8350c
+              - qcom,pm8916
+              - qcom,pmi632
+              - qcom,pmk8350
+    else:
+      properties:
+        pwm:
+          type: object
+          $ref: /schemas/leds/leds-qcom-lpg.yaml#
+
+unevaluatedProperties: false
 
 examples:
   - |
diff --git a/include/dt-bindings/nvmem/qcom,pmic-sdam.h b/include/dt-bindings/nvmem/qcom,pmic-sdam.h
new file mode 100644
index 000000000000..c8dfba9b489f
--- /dev/null
+++ b/include/dt-bindings/nvmem/qcom,pmic-sdam.h
@@ -0,0 +1,15 @@
+/* SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause) */
+/*
+ * Copyright (c) Qualcomm Technologies, Inc. and/or its subsidiaries.
+ */
+
+#ifndef _DT_BINDINGS_NVMEM_QCOM_PMIC_SDAM_H
+#define _DT_BINDINGS_NVMEM_QCOM_PMIC_SDAM_H
+
+/*
+ * Offset in the memory of SDAM module n. The modules are numbered starting
+ * from 1, each of them has 128 bytes of memory.
+ */
+#define PMIC_SDAM(n, offset)		(((n) - 1) * 0x80 + (offset))
+
+#endif

-- 
2.47.3

