From: Cryolitia PukNgae <cryolitia@uniontech.com>
Date: Thu, 10 Dec 2026 15:18:42 +0800
Subject: [PATCH 2/2] Documentation: hwmon: (gpd-fan) Update Duo and Win 5
 documentation
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-gpd-v1-2-299f1027eeec@uniontech.com>
References: <20261210-gpd-v1-0-299f1027eeec@uniontech.com>
In-Reply-To: <20261210-gpd-v1-0-299f1027eeec@uniontech.com>
To: Cryolitia PukNgae <cryolitia@uniontech.com>, 
 Guenter Roeck <linux@roeck-us.net>, Jonathan Corbet <corbet@lwn.net>, 
 Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>
Cc: linux-hwmon@vger.kernel.org, linux-doc@vger.kernel.org, 
 Antheas Kapenekakis <lkml@antheas.dev>, 
 Alexei Solcanu <alexei.solcanu@pm.me>, Pei Xiao <xiaopei01@kylinos.cn>, 
 Dom Rodriguez <shymega@shymega.org.uk>, zhanjun@uniontech.com, 
 kernel@uniontech.com
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796887122; l=1090;
 i=cryolitia@uniontech.com; s=20260401; h=from:subject:message-id;
 bh=yM6WXKuzRIXNvqiTxjBIgPTknxC84MD4qcLevBae75U=;
 b=tpVOdcuQh025tFkgOJIua3OhFH1XVetH4XU4c3gHvgCB3dNGvXP8jMSODFG5OiCBgYNyOOo8B
 jfKG+7/EAf0AyIzMVOYhmLiTUXYXdabDQrKgPkdyespID+Cn5B88hzW
X-Developer-Key: i=cryolitia@uniontech.com; a=ed25519;
 pk=kF6wBkp7j9167keuk8Q9RvPgMRPuHlJztbLy0vbJ3K0=
X-Endpoint-Received: by B4 Relay for cryolitia@uniontech.com/20260401 with auth_id=710
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Document the duo board quirk instead of win_mini for the GPD Duo.
Add the GPD Win 5 to the supported devices and the duo quirk, which
it shares with the GPD Duo.

Reported-by: Dom Rodriguez <shymega@shymega.org.uk>
Closes: https://github.com/Cryolitia/gpd-fan-driver/issues/27
Signed-off-by: Cryolitia PukNgae <cryolitia@uniontech.com>
---
 Documentation/hwmon/gpd-fan.rst | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/Documentation/hwmon/gpd-fan.rst b/Documentation/hwmon/gpd-fan.rst
index b27657d33056..76b7a6d15580 100644
--- a/Documentation/hwmon/gpd-fan.rst
+++ b/Documentation/hwmon/gpd-fan.rst
@@ -22,6 +22,7 @@ Currently the driver supports the following handhelds:
  - GPD Win Mini (HX370)
  - GPD Pocket 4
  - GPD Duo
+ - GPD Win 5
  - GPD Win Max 2 (6800U)
  - GPD Win Max 2 2023 (7840U)
  - GPD Win Max 2 2024 (8840U)
@@ -50,7 +51,9 @@ gpd_fan_board
        - GPD Win Mini (8840U)
        - GPD Win Mini (HX370)
        - GPD Pocket 4
+   - duo
        - GPD Duo
+       - GPD Win 5
    - mpc2
        - GPD Micro PC 2
 

-- 
2.56.1

