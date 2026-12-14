From: Sourajyoti Basak <wiz28@protonmail.com>
Date: Mon, 14 Dec 2026 10:46:46 +0530
Subject: [PATCH] hwmon: (yogafan) Drop nonexistent second fan on IdeaPad 3
 15ALC6 Ub
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-yogafan-single-fan-v1-1-d2d40702b7b1@protonmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMywqDMBCF4VeRWTdg4g18ldJFNDNxRKJkWlHEd
 zfW3fkW5z9AMDIKtNkBEVcWnkOCfmXQDzZ4VOySweSm1kaXap+9JRuUcPATqnsWjiqipukcFpC
 OS0Ti7R99fx7Lrxux/94lOM8L/c5ZvHYAAAA=
X-Change-ID: 20261214-yogafan-single-fan-3df5ff77bde3
To: Sergio Melas <sergiomelas@gmail.com>, 
 Guenter Roeck <linux@roeck-us.net>, Jonathan Corbet <corbet@lwn.net>, 
 Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>
Cc: linux-hwmon@vger.kernel.org, linux-doc@vger.kernel.org, 
 Sourajyoti Basak <wiz28@protonmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=2730; i=wiz28@protonmail.com;
 h=from:subject:message-id; bh=h932/Wk6mCzRD9kXrzdDEVvyPYz8M3t3pP2XCYtAxM4=;
 b=owEBbQKS/ZANAwAKAVFIHiywO/RaAcsmYgBrH3u/RSBpdWK7llcWwDjHsNuxR1JGjj2o/znCJ
 CprYJ3Hmi2JAjMEAAEKAB0WIQQgHAwNVCJBw6uKChlRSB4ssDv0WgUCax97vwAKCRBRSB4ssDv0
 Wrj+EACVZdei7I6w0x1lyA4LP+txzjf/w1zFNxIbM5e75ut0sBCeuKKayT3KmLovce7byPBalG1
 ANdD97EU2klonpHtqecVeH40Kz65MAji0SkJQam5iK/Os0vF1400omON6eKYX9es5AAAfJ3l9Nw
 Qckrf6GbW2+wk3cqmAEJ39oXNLb3BwFptKYtHqw4ovwOvFtM4ZxpXYKDgTGzXlrrhQTg/JeHOOe
 BBcOiC+4OFEKY2fF4lSH5To3GcIYlQnKmV6hgVfcOK/IfdmnbRD7HDPD/Nl1qVXkqZfeGOUKV0d
 sEzQpaUUrO73AheMvQm3YBmnUYJnqhJhqOEJP9rkL5gYSc0Dp6JWA1FUnpA3lMAEpKcipQqvCW8
 FEhVLS52wm3FdYtt+e0heDph0/qyrv/0Xr+vjMMe6IT3/FMpoPJgsb1FVxhALkCBJ5m/+UaoerC
 AbGjBnSCXwc7PDFjnbE3UI9snh/ed2PvfnkxP2L7HGS97w6R/3GYzi1JQ00Ap+gN0PdzBdJ8itF
 NRrhoAjkCHOAvC4Y5hH6zMTTYToWyv7xcM10hU+6NeR21yM8feH+3/xzbcmMkJog/0UNexa3D80
 bToCyYmMnNtiBuGO135mZ6gd7fJTrKB6A5t4DcQebw0Y9oV9fVtPItKidRxQ27oQEHubGgzNbZv
 MqOxaKND0EOLPng==
X-Developer-Key: i=wiz28@protonmail.com; a=openpgp;
 fpr=201C0C0D542241C3AB8A0A1951481E2CB03BF45A
X-Endpoint-Received: by B4 Relay for wiz28@protonmail.com/default with auth_id=1862
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Lenovo IdeaPad 3 15ALC6 Ub (82KU) entry is configured with two fans,
read from the FANS and FA2S EC fields. The machine has only one, so the
driver exposes a fan2_input that always reads 0.

Lenovo's part replacement guide for type 82KU lists a single system fan.
Under CPU load, fan1 rose from 1900 to 3200 RPM while fan2 stayed at 0.

Use the single fan configuration, which reads only FANS, and update the
documentation table to match.

Tested on my IdeaPad 3 15ALC6 Ub with hwmon-next (7.4-rc6): only fan1 is
exposed.

An AI assistant (Claude) helped draft this commit message.

Fixes: b1c986faa7a9 ("hwmon: (yogafan) Add support for new Lenovo models")
Signed-off-by: Sourajyoti Basak <wiz28@protonmail.com>
---
Earlier report, with the DSDT dump:
https://github.com/sergiomelas/lenovo-linux-drivers/issues/11
---
 Documentation/hwmon/yogafan.rst | 2 +-
 drivers/hwmon/yogafan.c         | 2 +-
 2 files changed, 2 insertions(+), 2 deletions(-)

diff --git a/Documentation/hwmon/yogafan.rst b/Documentation/hwmon/yogafan.rst
index 4cbcd1258..b49dbb3ad 100644
--- a/Documentation/hwmon/yogafan.rst
+++ b/Documentation/hwmon/yogafan.rst
@@ -89,7 +89,7 @@ immediately to ensure the user knows the fan has stopped.
  -------------------------------------------------------------------------------------------------------
  82N7           | Yoga 14cACN 2021    | 0x06      | \_SB.PCI0.LPC0.EC0.FANS        |  8-bit | 100
  81TD           | Yoga 740-15IML      | 0x06      | \_SB.PCI0.LPCB.EC0.FANS        |  8-bit | 100
- 82KU           | IdeaPad 3 15ALC6 Ub | 0x06      | \_SB.PCI0.LPC0.EC0.FANS/FA2S   |  8-bit | 100
+ 82KU           | IdeaPad 3 15ALC6 Ub | 0x06      | \_SB.PCI0.LPC0.EC0.FANS        |  8-bit | 100
  80V2 / 81C3    | Yoga 710/720        | 0x06      | \_SB.PCI0.LPC0.EC0.FAN0        |  8-bit | 100
  83E2           | Yoga Pro 7          | 0xFE      | \_SB.PCI0.LPC0.EC0.FANS        |  8-bit | 100
  83DN           | Yoga Pro 9 16IMH9   | 0x06/0xFE | \_SB.PC00.LPCB.EC0.FANS/FA2S   |  8-bit | 100
diff --git a/drivers/hwmon/yogafan.c b/drivers/hwmon/yogafan.c
index c54102028..6fb7960dd 100644
--- a/drivers/hwmon/yogafan.c
+++ b/drivers/hwmon/yogafan.c
@@ -249,7 +249,7 @@ static const struct dmi_system_id yogafan_quirks[] = {
 			DMI_MATCH(DMI_SYS_VENDOR, "LENOVO"),
 			DMI_MATCH(DMI_PRODUCT_FAMILY, "IdeaPad 3 15ALC6 Ub"),
 		},
-		.driver_data = (void *)&xiaoxin_8bit_dual_cfg,
+		.driver_data = (void *)&yoga_8bit_fans_cfg,
 	},
 	{
 		.ident = "Lenovo IdeaPad 3 15ADA6",

---
base-commit: d68da30432cbe77e9daf2f95e84d9aa3900e0cf0
change-id: 20261214-yogafan-single-fan-3df5ff77bde3

Best regards,
--  
Sourajyoti Basak <wiz28@protonmail.com>

