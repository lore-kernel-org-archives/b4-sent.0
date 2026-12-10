From: Cryolitia PukNgae <cryolitia@uniontech.com>
Date: Thu, 10 Dec 2026 15:18:41 +0800
Subject: [PATCH 1/2] hwmon: (gpd-fan) Allow forcing the Duo board quirk
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-gpd-v1-1-299f1027eeec@uniontech.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796887122; l=995;
 i=cryolitia@uniontech.com; s=20260401; h=from:subject:message-id;
 bh=r3RzHgBatEHHy60wsivNSC8QynoA8cfwiHLZOcwPCaM=;
 b=GnkStaLk9JwJ819y4P2EjOApr17IwO0VJThhGjMdTtxmpYoimhunYoqXqP5Jy4nCR6a5NLDJh
 rYrASHrJBNuAiJg0Cvft9iGIcFqSArt74QuNXFR2WXBGmdqT4ZIlwMd
X-Developer-Key: i=cryolitia@uniontech.com; a=ed25519;
 pk=kF6wBkp7j9167keuk8Q9RvPgMRPuHlJztbLy0vbJ3K0=
X-Endpoint-Received: by B4 Relay for cryolitia@uniontech.com/20260401 with auth_id=710
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The GPD Duo board data is not listed in gpd_module_drvdata, so the
gpd_fan_board parameter cannot select its quirk explicitly.

Add the missing entry.

Reported-by: Dom Rodriguez <shymega@shymega.org.uk>
Link: https://github.com/Cryolitia/gpd-fan-driver/issues/27
Signed-off-by: Cryolitia PukNgae <cryolitia@uniontech.com>
---
 drivers/hwmon/gpd-fan.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/drivers/hwmon/gpd-fan.c b/drivers/hwmon/gpd-fan.c
index 547d6d0bff54..ea9b51a053b6 100644
--- a/drivers/hwmon/gpd-fan.c
+++ b/drivers/hwmon/gpd-fan.c
@@ -244,7 +244,8 @@ static const struct dmi_system_id dmi_table[] = {
 };
 
 static const struct gpd_fan_drvdata *gpd_module_drvdata[] = {
-	&gpd_win_mini_drvdata, &gpd_win4_drvdata, &gpd_wm2_drvdata, &gpd_mpc2_drvdata, NULL
+	&gpd_win_mini_drvdata, &gpd_win4_drvdata, &gpd_wm2_drvdata,
+	&gpd_mpc2_drvdata, &gpd_duo_drvdata, NULL
 };
 
 // Helper functions to handle EC read/write

-- 
2.56.1

