From: David Heidelberg <david@ixit.cz>
Date: Sun, 20 Dec 2026 13:44:33 +0100
Subject: [PATCH] power: supply: bq27xxx: Warn on unrecognized replacement
 batteries
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261220-op6-bq27541-repl-v1-1-cc5c59e305ce@ixit.cz>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ7CIBBA0as0s3YSh7YYvIpxIWWoYwxF0MaEc
 HexXb7F/wUyJ+EM565A4lWyLKGBDh1M91uYGcU1gzoqTYoMLlGjfanTOBAmjk8kz2aw5HtyHlo
 WE3v5bsvLdXf+2AdP7/8Hav0BeNUfC3QAAAA=
X-Change-ID: 20261219-op6-bq27541-repl-1fe94b1f31df
To: =?utf-8?q?Pali_Roh=C3=A1r?= <pali@kernel.org>, 
 Sebastian Reichel <sre@kernel.org>, 
 Rinat Muhamedgaliev <rinat.muhamedgaliev@gmail.com>
Cc: Sebastian Reichel <sebastian.reichel@collabora.com>, 
 linux-pm@vger.kernel.org, phone-devel@vger.kernel.org, 
 Marco Mattiolo <marco.mattiolo@hotmail.it>, 
 David Heidelberg <david@ixit.cz>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=4007; i=david@ixit.cz;
 h=from:subject:message-id; bh=g2MWmBY7daNfCydW+wZqku5DTDKpQ8xk8LRqCVwTYwk=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrJ82x2tfI3VQZ/DNKbwmtiOQqqeHP14TB5MVcJ
 0fa2yHNv/6JAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCayfNsQAKCRBgAj/E00kg
 cqXND/wJSR/JUAYKMb5owx43h6HH2p/+PzJP2vPafulgFeEtcSAWfPpZDKIhHh57sVMBE8Wfy2o
 DNcIwWwQn14kfOoTLolhyuXVScGc1+MWKx0VRhw899w7IY87eBkpsqIUKlyhG8mX5L3AfG1Opfb
 Ouio6VvXFD3UCZNmDAhWV7GvNu0o7WiHsCc4V1qlR5iiOkm2a7Sr5cbEY27WNcZ53y4N+UMHA0k
 lO0ThoKMmHsZHKU0++wtTuN/bCwakmPHBmU/3eleYc3BCm26h0ThWE1bDm8+pPwESBJtpXVeuUf
 khryZk9LNRv9LG/2eJ7yDnGyB6gsXAcxHl1Mxg1QE2E3wteaB2IRjFRS+G2Y9rrFeYP/d9vSA+i
 q+MkgfWB1JG0qyCSPR2MDU0y2RLYZ8tJrlMUFO3LdiYI6vVW46CLJ7GWQa1cTYniLvjS3DcO2GW
 iYWO+L1wsYbocSrteTL93GQXmBNkFKaNzbT1TKqbIfwQjH1cdLz/GmoPNtJRByTkZF+gqPQQf6V
 aGxjewKIlyhmxbX7xfJqrQR+5ApHYAcjNmmDPDHMqkaKUDNc7U3w5WDjONm9QSWxK9TDNdCDeHF
 1SV7nZawU62iPLDfuEXYno83GIGo85A5qeYuBpo0TXLzZhcTE0nv7sFqUfnSJhnZRxC4lxK1lkF
 +UTXDlbH6h2vw7w==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Rejecting batteries with an unrecognized device type can prevent
replacement batteries that previously worked from being used.

While the detected fuel gauge is non-genuine, there is no need to
hard-fail. Keep supporting these batteries, but emit a warning to
notify the user that an unrecognized replacement part is being used.

Captured dmesg output:
  bq27xxx-battery 10-0055: unrecognized DeviceType 0x7411

Reported-by: Marco Mattiolo <marco.mattiolo@hotmail.it>
Link: https://gitlab.com/sdm845-mainline/linux/-/work_items/72
Fixes: 15687e5a48e7 ("power: supply: bq27xxx: detect bq27541 behind bq27411 compatible")
Signed-off-by: David Heidelberg <david@ixit.cz>
---
kernel:
  bq27xxx-battery 10-0055: Non-genuine fuel gauge detected!
  bq27xxx-battery 10-0055: detected DeviceType 0x7411 instead of expected 0x0421
  bq27xxx-battery 10-0055: data memory update not supported for chip

upower:
Device: /org/freedesktop/UPower/devices/battery_bq27411_0
  native-path:          bq27411-0
  vendor:               Texas Instruments
  power supply:         yes
  updated:              dom 20 dic 2026, 11:37:45 (10 seconds ago)
  has history:          yes
  has statistics:       yes
  battery
    present:             yes
    rechargeable:        yes
    state:               discharging
    warning-level:       none
    energy:              8,448 Wh
    energy-empty:        0 Wh
    energy-full:         12,2056 Wh
    energy-full-design:  16,72 Wh
    voltage-min-design:  3,2 V
    voltage-max-design:  4,4 V
    capacity-level:      Normal
    energy-rate:         0,7436 W
    voltage:             3,885 V
    charge-cycles:       302
    time to empty:       11,4 hours
    percentage:          63%
    temperature:         19,2 degrees C
    capacity:            73%
    technology:          lithium-ion
    icon-name:          'battery-full-symbolic'
  History (charge):
    1797763005  63,000  discharging
    1797762968  64,000  discharging
  History (rate):
    1797763065  0,744   discharging
    1797763035  0,757   discharging
    1797763005  1,606   discharging
    1797762968  3,221   discharging
    1797762968  0,000   unknown
  History (voltage):
    1797763065  3,885   discharging
    1797763035  3,878   discharging
    1797763005  3,827   discharging
    1797762968  3,704   discharging
    1797762968  0,000   unknown
---
 drivers/power/supply/bq27xxx_battery.c | 6 ++++++
 1 file changed, 6 insertions(+)

diff --git a/drivers/power/supply/bq27xxx_battery.c b/drivers/power/supply/bq27xxx_battery.c
index 5cc00501492d9..5d5018396879e 100644
--- a/drivers/power/supply/bq27xxx_battery.c
+++ b/drivers/power/supply/bq27xxx_battery.c
@@ -88,16 +88,17 @@
 #define BQ27XXX_SEALED			0x20
 #define BQ27XXX_SET_CFGUPDATE		0x13
 #define BQ27XXX_SOFT_RESET		0x42
 #define BQ27XXX_RESET			0x41
 #define BQ27XXX_DEVICE_TYPE		0x0001
 
 #define BQ27411_DEVICE_TYPE		0x0421
 #define BQ27541_DEVICE_TYPE		0x0541
+#define BQ27541_COMPAT_DEVICE_TYPE	0x7411
 
 #define BQ27XXX_RS			(20) /* Resistor sense mOhm */
 #define BQ27XXX_POWER_CONSTANT		(29200) /* 29.2 µV^2 * 1000 */
 #define BQ27XXX_CURRENT_CONSTANT	(3570) /* 3.57 µV * 1000 */
 
 #define INVALID_REG_ADDR	0xff
 
 /*
@@ -1200,16 +1201,21 @@ static int bq27xxx_battery_check_device_type(struct bq27xxx_device_info *di)
 
 	switch (ret) {
 	case BQ27411_DEVICE_TYPE:
 		detected_chip = BQ27411;
 		break;
 	case BQ27541_DEVICE_TYPE:
 		detected_chip = BQ27541;
 		break;
+	case BQ27541_COMPAT_DEVICE_TYPE:
+		detected_chip = BQ27541;
+		dev_warn(di->dev,
+			 "Non-genuine fuel gauge detected!\n");
+		break;
 	default:
 		dev_err(di->dev, "unrecognized DeviceType 0x%04x\n", ret);
 		return -ENODEV;
 	}
 
 	if (detected_chip == di->chip)
 		return 0;
 

---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261219-op6-bq27541-repl-1fe94b1f31df

Best regards,
--  
David Heidelberg <david@ixit.cz>

