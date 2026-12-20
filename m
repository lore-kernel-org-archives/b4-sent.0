From: Miao Tianzhong <3514767322@qq.com>
Date: Sun, 20 Dec 2026 14:05:28 +0800
Subject: [PATCH v5 1/6] dt-bindings: hwmon: add DS1621 family to
 trivial-devices
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-ds1621-v1-v5-1-fedbd9ed7771@qq.com>
References: <20261220-ds1621-v1-v5-0-fedbd9ed7771@qq.com>
In-Reply-To: <20261220-ds1621-v1-v5-0-fedbd9ed7771@qq.com>
To: Guenter Roeck <linux@roeck-us.net>
Cc: linux-hwmon@vger.kernel.org, devicetree@vger.kernel.org, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>, 
 Miao Tianzhong <3514767322@qq.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797746730; l=1447;
 i=3514767322@qq.com; s=default; h=from:subject:message-id;
 bh=LXkdeJbjqf0orYd+lQt0D1ffH69TBSjW1BSapgeg1OU=;
 b=6hnhtQW8WeJ9UcVlRD/2k0xlykvbELSNo3Jt24F4j1jNsK5jYfOnA0JHam60YXKjOu1bnXuOZ
 A4Ps+6C+Kf+BfOg01iAZ9GlSWC5l/j5WDdj0kFbW7rruKc8ols8i3Xt
X-Developer-Key: i=3514767322@qq.com; a=ed25519;
 pk=VaXiL+9MRiErF9XrJB+1t1IDrfFIVne11twJP7ImNgY=
X-Endpoint-Received: by B4 Relay for 3514767322@qq.com/default with auth_id=1791
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add compatible strings for the DS1621, DS1625, DS1721 and DS1731 digital
thermometers and thermostats to trivial-devices.yaml. DS1631 is already
listed there.

Acked-by: Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>
Signed-off-by: Miao Tianzhong <3514767322@qq.com>
---
 Documentation/devicetree/bindings/trivial-devices.yaml | 8 ++++++++
 1 file changed, 8 insertions(+)

diff --git a/Documentation/devicetree/bindings/trivial-devices.yaml b/Documentation/devicetree/bindings/trivial-devices.yaml
index a8b2b9deade4..208036761143 100644
--- a/Documentation/devicetree/bindings/trivial-devices.yaml
+++ b/Documentation/devicetree/bindings/trivial-devices.yaml
@@ -87,10 +87,18 @@ properties:
           - capella,cm3323
             # Cisco SPI Petra
           - cisco,spi-petra
+            # Digital Thermometer and Thermostat
+          - dallas,ds1621
+            # Digital Thermometer and Thermostat
+          - dallas,ds1625
             # High-Precision Digital Thermometer
           - dallas,ds1631
             # Total-Elapsed-Time Recorder with Alarm
           - dallas,ds1682
+            # Digital Thermometer and Thermostat
+          - dallas,ds1721
+            # Digital Thermometer and Thermostat
+          - dallas,ds1731
             # CPU Peripheral Monitor
           - dallas,ds1780
             # CPU Supervisor with Nonvolatile Memory and Programmable I/O

-- 
2.56.1

