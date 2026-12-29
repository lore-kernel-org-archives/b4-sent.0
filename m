From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Tue, 29 Dec 2026 18:17:03 +0200
Subject: [PATCH RFC v2 07/55] dt-bindings: spmi: Allow several user IDs per
 device
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-b4-spmi-pmic-flat-v2-7-93df25316059@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1514;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=4QP2aCnrFa4mJgWddC5iNJ5iMEaVBS2aS0EftJHCMjw=;
 b=owGbwMvMwMXYbdNlx6SpcZXxtFoSQ7bxXQ3umJBLahqTriQxCV54aa+kJ7jYMenevidhmyeze
 lQ7bLboZDRmYWDkYpAVU2TxKWiZGrMpOezDjqn1MINYmUCmMHBxCsBENB3Z/2f6OpYdrklcX5CV
 bBW8aMdk22M3g77/vF5e80awU+PvnJWflZK+/3gls+lSh2TUZb0LMq4Trt3OfdHSLsLCXy+Qw38
 rNur6kxeZtbwcmjrXV+iuEHReoqk2b66ozs9L/6fvEolwUkqK/zKTr5J/u8d05yUtgmvDGPcKXp
 GdOdFKfP5fz7NPSpd0qe1l+n/49ZZsr3zL21VZ6mx3/+r6XzD0+LneNSxVXEW4J/pqaNrzgx4al
 hXftT5d+cYi3imRcVvpCFvF8387ix4ttv90gmsuX7XmkZK8j7dWGJqLWu1T70+fYlPisakv29q3
 bLtio0fI8V9e0Yrqf5Xanv4wuOKsaln7U0SRcwbj8d0uAA==
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A single SPMI device can respond to several user IDs. It is common for
Qualcomm PMICs, which split their peripherals between two of them. The
schema permits just one reg entry, forcing such a PMIC to be described
as two unrelated devices.

Allow listing all user IDs used by the device.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 Documentation/devicetree/bindings/spmi/spmi.yaml | 18 ++++++++++--------
 1 file changed, 10 insertions(+), 8 deletions(-)

diff --git a/Documentation/devicetree/bindings/spmi/spmi.yaml b/Documentation/devicetree/bindings/spmi/spmi.yaml
index c1b06fa5c631..d65e74f79eb9 100644
--- a/Documentation/devicetree/bindings/spmi/spmi.yaml
+++ b/Documentation/devicetree/bindings/spmi/spmi.yaml
@@ -37,15 +37,17 @@ patternProperties:
 
     properties:
       reg:
+        minItems: 1
+        maxItems: 16
+        description: one entry per user ID the device responds to
         items:
-          - minItems: 1
-            items:
-              - minimum: 0
-                maximum: 0xf
-              - enum: [ 0 ]
-                description:
-                  0 means user ID address. 1 is reserved for group ID
-                  address.
+          items:
+            - minimum: 0
+              maximum: 0xf
+            - enum: [ 0 ]
+              description:
+                0 means user ID address. 1 is reserved for group ID
+                address.
 
     required:
       - reg

-- 
2.47.3

