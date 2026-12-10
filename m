From: Cryolitia PukNgae <cryolitia@uniontech.com>
Subject: [PATCH 0/2] hwmon: (gpd-fan) Enable Duo board override and update
 documentation
Date: Thu, 10 Dec 2026 15:18:40 +0800
Message-Id: <20261210-gpd-v1-0-299f1027eeec@uniontech.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDI0MD3fSCFN3EFDPTxMQ0Q2NzE1MloMqCotS0zAqwKdGxEH5xaVJWanI
 JSKtSbS0AjO2OW2cAAAA=
X-Change-ID: 20261210-gpd-ad65aaf13745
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796887122; l=847;
 i=cryolitia@uniontech.com; s=20260401; h=from:subject:message-id;
 bh=+FxJHOTAeYeLVfiufg0xALh9hTK0s73E3LG7wdd6Jis=;
 b=/QvuwKbwHlKMnWRSDEWPupXQvh7A062fvllWCHxgDfapqRC+iO7OCQbO/GYCaVB4ReQLrlbbi
 y8zVAgXVtsMANpCFuNld9sALZly+/94uLikju6AW/j3C3es6xBY0fFj
X-Developer-Key: i=cryolitia@uniontech.com; a=ed25519;
 pk=kF6wBkp7j9167keuk8Q9RvPgMRPuHlJztbLy0vbJ3K0=
X-Endpoint-Received: by B4 Relay for cryolitia@uniontech.com/20260401 with auth_id=710
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

I've been feeling quite low for a while and have only recently had a
chance to catch up on the development of this driver. Many thanks to
everyone who has contributed in the meantime.

This series makes the existing Duo quirk selectable through
gpd_fan_board and updates the documentation for the GPD Duo and Win 5.

Signed-off-by: Cryolitia PukNgae <cryolitia@uniontech.com>
---
Cryolitia PukNgae (2):
      hwmon: (gpd-fan) Allow forcing the Duo board quirk
      Documentation: hwmon: (gpd-fan) Update Duo and Win 5 documentation

 Documentation/hwmon/gpd-fan.rst | 3 +++
 drivers/hwmon/gpd-fan.c         | 3 ++-
 2 files changed, 5 insertions(+), 1 deletion(-)
---
base-commit: 07aa4b02beee4a457f4d96b3a26d1a51faa2538f
change-id: 20261210-gpd-ad65aaf13745

Best regards,
--  
Cryolitia PukNgae <cryolitia@uniontech.com>

