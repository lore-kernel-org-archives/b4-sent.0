From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sun, 27 Dec 2026 05:55:06 +0200
Subject: [PATCH RFC 02/48] dt-bindings: leds: leds-qcom-lpg: Allow using
 NVMEM cells for SDAM
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-b4-spmi-pmic-flat-v1-2-b3488aad9392@oss.qualcomm.com>
References: <20261227-b4-spmi-pmic-flat-v1-0-b3488aad9392@oss.qualcomm.com>
In-Reply-To: <20261227-b4-spmi-pmic-flat-v1-0-b3488aad9392@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=2832;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=I/u15OLiBATCQosvxaOss6w2kmgCUPtte82dxqdy+Zw=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrMIwe0UhrFD00BV0uB/JS7La8I/c8hwdVPZxab
 a8HfGFZAymJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCazCMHgAKCRCLPIo+Aiko
 1WQoCACVYprXMdFbrd/6oyrsEB8nmiKvRxnfmh+Ne5OBLJ2fwsyF/SbOsiXGzQ9wRG7BBa/ieGg
 TQ9T+sIU2qSTqCCJ2Ff4C2IyhqM8XK/IRtpDixNhgTMn7Y3sbRgBsnjag19LepDk6Qbzntzlor6
 QQBTsTQ7CX/1IXCb8LnuweKqu8uKXswqXLI3AHnc/GdyKal68/a7Fw1unPIw38Oi2O7LrFP4Bpx
 oze4GQK1FWC/ME5EdW43rGgIL157QK30B6rtbjRz/gJlC3tt1oEORnXCE5auIObY237XJdtFC1E
 XAxyW7vlC3mFE/9ZqbRFg3JZZxLkaHPI5v3y01VCnLpkUiQp
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The LPG uses the nvmem property to refer to the SDAM modules with the
channel data and the LUT, which requires each module to be an NVMEM device.
This is not the case for the PMICs described by a single node: they have
one NVMEM device for all SDAM modules and the nvmem property has no way to
select one of them.

Allow describing the modules with the NVMEM cells instead.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 .../devicetree/bindings/leds/leds-qcom-lpg.yaml    | 51 ++++++++++++++++++++++
 1 file changed, 51 insertions(+)

diff --git a/Documentation/devicetree/bindings/leds/leds-qcom-lpg.yaml b/Documentation/devicetree/bindings/leds/leds-qcom-lpg.yaml
index 3da0fe532e74..893081907ce5 100644
--- a/Documentation/devicetree/bindings/leds/leds-qcom-lpg.yaml
+++ b/Documentation/devicetree/bindings/leds/leds-qcom-lpg.yaml
@@ -94,6 +94,20 @@ properties:
       - const: lpg_chan_sdam
       - const: lut_sdam
 
+  nvmem-cells:
+    description:
+      The same SDAM modules as in the nvmem property, described by the cells
+      covering the whole memory of the module (128 bytes). It has to be used if
+      the PMIC provides a single NVMEM device for all of its SDAM modules.
+    minItems: 1
+    maxItems: 2
+
+  nvmem-cell-names:
+    minItems: 1
+    items:
+      - const: lpg_chan_sdam
+      - const: lut_sdam
+
   qcom,pbs:
     $ref: /schemas/types.yaml#/definitions/phandle
     description: >
@@ -165,6 +179,8 @@ allOf:
       properties:
         nvmem: false
         nvmem-names: false
+        nvmem-cells: false
+        nvmem-cell-names: false
 
   - if:
       properties:
@@ -177,6 +193,10 @@ allOf:
           maxItems: 1
         nvmem-names:
           maxItems: 1
+        nvmem-cells:
+          maxItems: 1
+        nvmem-cell-names:
+          maxItems: 1
 
   - if:
       properties:
@@ -190,6 +210,18 @@ allOf:
           minItems: 2
         nvmem-names:
           minItems: 2
+        nvmem-cells:
+          minItems: 2
+        nvmem-cell-names:
+          minItems: 2
+
+  - if:
+      required:
+        - nvmem
+    then:
+      properties:
+        nvmem-cells: false
+        nvmem-cell-names: false
 
 examples:
   - |
@@ -306,3 +338,22 @@ examples:
         label = "blue";
       };
     };
+  - |
+    #include <dt-bindings/leds/common.h>
+
+    led-controller {
+      compatible = "qcom,pm8350c-pwm";
+
+      #address-cells = <1>;
+      #size-cells = <0>;
+      #pwm-cells = <2>;
+
+      nvmem-cells = <&lpg_chan_sdam>, <&lut_sdam>;
+      nvmem-cell-names = "lpg_chan_sdam", "lut_sdam";
+
+      led@1 {
+        reg = <1>;
+        color = <LED_COLOR_ID_GREEN>;
+        function = LED_FUNCTION_INDICATOR;
+      };
+    };

-- 
2.47.3

